//! A single, fixed paste shortcut. No clipboard payload or arbitrary key input.
use super::*;

const MANAGER_NAME: &str = "zwp_virtual_keyboard_manager_v1";
#[derive(Clone, Copy)]
pub(super) struct Pending {
    pub source: u32,
    pub deadline: Instant,
    pub sync: u32,
    pub window: u64,
}

fn terminal(app: &str) -> bool {
    matches!(
        app.to_ascii_lowercase().as_str(),
        "kitty"
            | "org.kde.konsole"
            | "alacritty"
            | "com.mitchellh.ghostty"
            | "foot"
            | "footclient"
            | "org.wezfurlong.wezterm"
            | "org.gnome.terminal"
            | "org.gnome.console"
            | "org.gnome.ptyxis"
            | "com.raggesilver.blackbox"
            | "xfce4-terminal"
            | "tilix"
    )
}

impl State {
    // Reply to wl_display.sync arrives after previous selection/cancellation events.
    pub(super) fn paste(&mut self, conn: &mut UnixStream, source: u32, window: &str) -> Result<()> {
        if let Some(p) = &mut self.pending_paste
            && p.source == source
            && p.sync == 0
            && Instant::now() < p.deadline
            && let Ok(id) = window.parse::<u64>()
        {
            self.source += 1;
            p.window = id;
            p.sync = self.source;
            conn.write_all(&packet(DISPLAY, 0, &[p.sync], None, &[]))?;
        } else {
            skipped()?;
        }
        Ok(())
    }

    pub(super) fn finish_paste(&mut self, conn: &mut UnixStream) -> Result<()> {
        let Some(p) = self.pending_paste.take() else {
            return Ok(());
        };
        let Some(&manager) = self.globals.get(MANAGER_NAME) else {
            return skipped();
        };
        if !self.sources.contains_key(&p.source) || Instant::now() >= p.deadline {
            return skipped();
        }
        let Ok(win) = crate::niri::query("FocusedWindow") else {
            return skipped();
        };
        if win["id"].as_u64() != Some(p.window) || Instant::now() >= p.deadline {
            return skipped();
        }
        let shift = terminal(win["app_id"].as_str().unwrap_or_default());
        // Keep the seat's own keymap. Submit physical key events in one batch.
        let fd = File::open("/dev/null")?;
        if self.keyboard_manager == 0 {
            self.source += 1;
            self.keyboard_manager = self.source;
            conn.write_all(&packet(
                REGISTRY,
                0,
                &[manager],
                Some(MANAGER_NAME),
                &[1, self.keyboard_manager],
            ))?;
        }
        self.source += 1;
        let keyboard = self.source;
        conn.write_all(&packet(
            self.keyboard_manager,
            0,
            &[SEAT, keyboard],
            None,
            &[],
        ))?;
        // WL_KEYBOARD_KEYMAP_FORMAT_NO_KEYMAP uses the compositor layout on Biri.
        socket::send(
            conn,
            &packet(keyboard, 0, &[0, 0], None, &[]),
            fd.as_raw_fd(),
        )?;
        let mut batch = Vec::new();
        const CTRL: u32 = 29;
        const SHIFT: u32 = 42;
        const V: u32 = 47;
        let keys = if shift {
            &[CTRL, SHIFT, V][..]
        } else {
            &[CTRL, V][..]
        };
        for (down, code) in keys
            .iter()
            .map(|k| (1, k))
            .chain(keys.iter().rev().map(|k| (0, k)))
        {
            batch.extend(packet(keyboard, 1, &[0, *code, down], None, &[]));
        }
        batch.extend(packet(keyboard, 3, &[], None, &[]));
        conn.write_all(&batch)?;
        Ok(())
    }
}

fn skipped() -> Result<()> {
    writeln!(
        io::stdout().lock(),
        "{}",
        json!({"ok":true,"paste_skipped":true})
    )?;
    Ok(())
}

#[cfg(test)]
mod tests {
    #[test]
    fn shortcut_by_app() {
        assert!(super::terminal("KiTtY"));
        assert!(super::terminal("org.kde.konsole"));
        assert!(!super::terminal("firefox"));
    }
}

//! A single, fixed paste shortcut. No clipboard payload or arbitrary key input.
use super::*;

const MANAGER_NAME: &str = "zwp_virtual_keyboard_manager_v1";
#[derive(Clone, Copy)]
enum Stage {
    Offered,
    Waiting { callback: u32, window: u64 },
    Ready { window: u64 },
}

#[derive(Clone, Copy)]
pub(super) struct Pending {
    pub source: u32,
    pub deadline: Instant,
    stage: Stage,
}

impl Pending {
    pub(super) fn new(source: u32) -> Self {
        Self {
            source,
            deadline: Instant::now() + Duration::from_millis(450),
            stage: Stage::Offered,
        }
    }

    pub(super) fn is_echo(&self, types: &[String]) -> bool {
        !matches!(self.stage, Stage::Ready { .. }) && types.iter().any(|t| t == PRIVATE)
    }

    pub(super) fn acknowledge(&mut self, id: u32) -> bool {
        if let Stage::Waiting { callback, window } = self.stage
            && id == callback
        {
            self.stage = Stage::Ready { window };
            return true;
        }
        false
    }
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
    pub(super) fn cancel_paste(&mut self) -> Result<()> {
        if let Some(p) = self.pending_paste.take()
            && !matches!(p.stage, Stage::Offered)
        {
            skipped()?;
        }
        Ok(())
    }

    pub(super) fn paste(&mut self, conn: &mut UnixStream, source: u32, window: &str) -> Result<()> {
        let Some(p) = self
            .pending_paste
            .as_mut()
            .filter(|p| p.source == source && matches!(p.stage, Stage::Offered))
        else {
            return skipped();
        };
        let Some(window) = window
            .parse::<u64>()
            .ok()
            .filter(|_| Instant::now() < p.deadline)
        else {
            self.pending_paste = None;
            return skipped();
        };
        self.source += 1;
        p.stage = Stage::Waiting {
            callback: self.source,
            window,
        };
        conn.write_all(&packet(DISPLAY, 0, &[self.source], None, &[]))?;
        Ok(())
    }

    // Only called after processing the entire Wayland read, including events
    // following the sync callback. A partial event may still cancel the source.
    pub(super) fn finish_paste(&mut self, conn: &mut UnixStream) -> Result<()> {
        let Some(Pending {
            stage: Stage::Ready { window },
            source,
            deadline,
        }) = self.pending_paste
        else {
            return Ok(());
        };
        self.pending_paste = None;
        let Some(&manager) = self.globals.get(MANAGER_NAME) else {
            return skipped();
        };
        if !self.sources.contains_key(&source) || Instant::now() >= deadline {
            return skipped();
        }
        let Ok(win) = crate::niri::query("FocusedWindow") else {
            return skipped();
        };
        if win["id"].as_u64() != Some(window) || Instant::now() >= deadline {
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
        let destroy = packet(keyboard, 3, &[], None, &[]);
        batch.extend_from_slice(&destroy);

        // Keyboard setup can block. Recheck focus immediately before committing.
        // Niri IPC and Wayland have no shared atomic check-and-send operation.
        // Defer to manual paste if events arrived while we were querying Niri.
        let focused = crate::niri::query("FocusedWindow").is_ok_and(|current| {
            current["id"].as_u64() == Some(window) && current["app_id"] == win["app_id"]
        });
        let mut incoming = [
            Poll::new(conn.as_raw_fd(), false),
            Poll::new(io::stdin().as_raw_fd(), false),
        ];
        socket::wait(&mut incoming, 0)?;
        if !focused || incoming.iter().any(Poll::ready) || Instant::now() >= deadline {
            conn.write_all(&destroy)?;
            return skipped();
        }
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

use std::env;

// The desktop of the current login wins over variables inherited from a previous one.
// Keep the choice fixed across IPC disconnects. Probe the selected endpoint at launch.
fn select(desktops: &[String], socket: bool) -> bool {
    for desktop in desktops {
        for name in desktop.split(':') {
            if name.eq_ignore_ascii_case("umbriel") {
                return true;
            }
            if name.eq_ignore_ascii_case("niri") || name.eq_ignore_ascii_case("biri") {
                return false;
            }
        }
    }
    socket
}

pub fn umbriel() -> bool {
    select(
        &["XDG_CURRENT_DESKTOP", "XDG_SESSION_DESKTOP"]
            .map(|key| env::var(key).unwrap_or_default()),
        env::var_os("UMBRIEL_SOCKET").is_some_and(|s| !s.is_empty()),
    )
}

#[cfg(test)]
mod tests {
    use super::select;
    #[test]
    fn explicit_session_overrides_inherited_sockets() {
        assert!(!select(&["Niri:wlroots".into(), "umbriel".into()], true));
        assert!(!select(&["Biri".into()], true));
        assert!(select(&["Umbriel".into(), "niri".into()], false));
        assert!(select(&[], true));
        assert!(!select(&[], false));
    }
}

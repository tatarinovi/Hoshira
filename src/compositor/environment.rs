use std::env;

pub fn umbriel() -> bool {
    env::var_os("UMBRIEL_SOCKET").is_some_and(|s| !s.is_empty())
        || ["XDG_CURRENT_DESKTOP", "XDG_SESSION_DESKTOP"]
            .iter()
            .filter_map(|key| env::var(key).ok())
            .any(|s| {
                s.split(':')
                    .any(|name| name.eq_ignore_ascii_case("umbriel"))
            })
}

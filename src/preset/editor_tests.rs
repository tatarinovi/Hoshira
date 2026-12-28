use super::*;

#[test]
fn shortcuts_resolve_mod_and_modifier_order() {
    let source = "binds { Mod+Shift+Q { close-window; }; }";
    let add = json!({"old":"","key":"Shift+Super+q","action":"quit"});
    assert_eq!(
        shortcut_with_mod(source, &add, "Super").unwrap_err().code,
        "duplicate"
    );
    assert!(shortcut_with_mod(source, &add, "Alt").is_ok());
    let files = BTreeMap::from([(
        "cfg/input.kdl".to_owned(),
        "input { mod-key \"Alt\"; }".to_owned(),
    )]);
    assert_eq!(mod_key(&files).unwrap(), "Alt");
}

#[test]
fn devices_create_missing_blocks_without_rewriting_siblings() {
    let source = "input { mouse { scroll-factor 2.5; }; } // keep\n";
    let patch = json!({"layouts":"us,ru","repeat_delay":420,"pad_lock":true,"mouse_accel":"flat","workspace_delay":200});
    let next = options::update(source.into(), &patch, true).unwrap();
    assert!(next.contains("scroll-factor 2.5;"));
    assert!(next.contains("// keep"));
    let values = options::read(&next, true).unwrap();
    assert_eq!(values["repeat_delay"], 420.);
    assert_eq!(values["layouts"], "us,ru");
    assert_eq!(values["mouse_accel"], "flat");
    assert_eq!(values["workspace_delay"], 200.);
    assert_eq!(values["pad_lock"], true);
    let next = options::update(next, &json!({"pad_lock":false,"mouse_accel":""}), true).unwrap();
    assert!(!next.contains("drag-lock") && !next.contains("accel-profile"));
    for bad in [
        json!({"layouts":"../us"}),
        json!({"pad_speed":2}),
        json!({"pad_accel":"wrong"}),
        json!({"unknown":true}),
    ] {
        assert!(options::update(source.into(), &bad, true).is_err());
    }
}

#[test]
fn widths_support_proportions_and_pixels() {
    let source = "layout { gaps 6; }";
    let next = update_geometry(
        source,
        &json!({"widths":"33.5%, 750","focus_color":"#FF3322","centering":"always"}),
    )
    .unwrap();
    let values = geometry(&next).unwrap();
    assert_eq!(values["widths"], "33.5%, 750");
    assert_eq!(values["focus_color"], "#FF3322");
    assert_eq!(values["centering"], "always");
    let single = update_geometry(&next, &json!({"initial_width":"620"})).unwrap();
    assert_eq!(geometry(&single).unwrap()["initial_width"], "620");
    let automatic = update_geometry(&single, &json!({"initial_width":""})).unwrap();
    assert_eq!(geometry(&automatic).unwrap()["initial_width"], "");
    assert!(update_geometry(source, &json!({"initial_width":"25%, 75%"})).is_err());
    assert!(next.contains("gaps 6"));
    assert!(update_geometry(source, &json!({"widths":"120%"})).is_err());
    assert!(update_geometry(source, &json!({"border_color":"#xyz"})).is_err());
    assert!(
        update_geometry(
            "layout { preset-column-widths { fixed 200; /* keep */ }; }",
            &json!({"widths":"30%"})
        )
        .is_err()
    );
}

#[test]
fn workspace_names_are_escaped_and_unique() {
    let source = "include \"cfg/input.kdl\"\nworkspace \"One\"\n";
    let next = entries::update(
        source,
        "workspaces",
        &json!({"index":-1,"name":"Two { \"","output":"DP-1"}),
    )
    .unwrap();
    assert!(next.starts_with(source));
    assert_eq!(
        entries::read(&next, "workspaces").unwrap()[1]["output"],
        "DP-1"
    );
    assert!(entries::update(&next, "workspaces", &json!({"index":1,"name":"one"})).is_err());
    let moved = entries::update(&next, "workspaces", &json!({"index":1,"output":""})).unwrap();
    assert!(!moved.contains("open-on-output"));
    assert!(entries::update(source, "workspaces", &json!({"index":3,"delete":true})).is_err());
}

#[test]
fn startup_toggle_and_argv_are_lossless() {
    let original =
        "/-spawn-at-startup \"kitty\" \"-e\" \"fish\" // note\nspawn-sh-at-startup \"keep\"\n";
    let next = entries::update(original, "autostart", &json!({"index":0,"enabled":true})).unwrap();
    assert_eq!(next, &original[2..]);
    let restored =
        entries::update(&next, "autostart", &json!({"index":0,"enabled":false})).unwrap();
    assert_eq!(restored, original);
    let changed =
        entries::update(original, "autostart", &json!({"index":0,"delete":true})).unwrap();
    assert!(!changed.contains("/-"));
    assert_eq!(
        entries::read(&changed, "autostart").unwrap()[0]["command"],
        "keep"
    );
    assert!(
        entries::update(
            original,
            "autostart",
            &json!({"index":-1,"shell":false,"command":"[]"})
        )
        .is_err()
    );
}

#[test]
fn rules_preserve_unknown_options_and_reject_ambiguous_matchers() {
    let original = "window-rule { match app-id=\"^kitty$\"; opacity 0.9; draw-border-with-background false; }\nwindow-rule { match title=\"A\"; match title=\"B\"; open-floating true; }\n";
    let next = entries::update(
        original,
        "rules",
        &json!({"index":0,"opacity":null,"radius":10,"floating":true}),
    )
    .unwrap();
    let values = entries::read(&next, "rules").unwrap();
    assert_eq!(values[0]["app"], "^kitty$");
    assert_eq!(values[0]["floating"], true);
    assert_eq!(values[1]["readonly"], true);
    assert!(next.contains("draw-border-with-background false"));
    assert!(!next.contains("opacity"));
    assert!(entries::update(original, "rules", &json!({"index":1,"delete":true})).is_err());
    assert!(entries::update(original, "rules", &json!({"index":0,"unknown":true})).is_err());
    assert!(entries::update(original, "rules", &json!({"index":-1,"app":"x"})).is_err());
}

#[test]
fn separate_rules_preserve_order_and_reject_ambiguous_sources() {
    let original = "window-rule { opacity 0.9; }\nworkspace \"dev\"\nwindow-rule { match app-id=\"X\"; open-floating true; }\n";
    let (config, rules) = split_rules(original).unwrap();
    assert_eq!(
        config,
        "include \"cfg/window-rules.kdl\"\nworkspace \"dev\"\n"
    );
    assert_eq!(
        entries::read(original, "rules").unwrap(),
        entries::read(&rules, "rules").unwrap()
    );
    let mut files = BTreeMap::from([(CONFIG.to_string(), original.to_string())]);
    assert_eq!(rules_file(&files).unwrap(), CONFIG);
    files.insert(RULES.into(), rules);
    assert!(rules_file(&files).is_err());
    files.insert(CONFIG.into(), config);
    assert_eq!(rules_file(&files).unwrap(), RULES);
    assert!(split_rules("window-rule {}\ninclude \"cfg/layout.kdl\"\n").is_err());
}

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
fn rules_preserve_unknown_options_and_multiple_matchers() {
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
    assert_eq!(values[1]["matches"][1]["title"], "B");
    assert!(next.contains("draw-border-with-background false"));
    assert!(!next.contains("opacity"));
    assert!(entries::update(original, "rules", &json!({"index":1,"app":"x"})).is_err());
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

#[test]
fn startup_managed_entries_roundtrip_and_reject_invalid_settings() {
    let patch = json!({"index":-1,"command":r#"["gtk-launch","org.telegram.desktop.desktop"]"#,
        "shell":false, "enabled":false, "workspace":"Связь", "delay":300, "network":true, "app_id":"org.telegram.desktop"});
    let file = entries::update("// keep\n", "autostart", &patch).unwrap();
    assert!(file.starts_with("// keep\n\n/-spawn-at-startup "));
    let read = entries::read(&file, "autostart").unwrap();
    for (field, expected) in patch.as_object().unwrap() {
        if field != "index" {
            assert_eq!(read[0][field], *expected);
        }
    }
    let next = entries::update(&file, "autostart", &json!({"index":0,"enabled":true})).unwrap();
    assert_eq!(next, file.replace("/-spawn", "spawn"));
    let plain = entries::update(
        &file,
        "autostart",
        &json!({"index":0,"workspace":"","app_id":"","delay":0,"network":false}),
    )
    .unwrap();
    assert_eq!(
        plain,
        "// keep\n\n/-spawn-at-startup \"gtk-launch\" \"org.telegram.desktop.desktop\"\n"
    );
    for invalid in [
        json!({"index":0,"delay":301}),
        json!({"index":0,"delay":-1}),
        json!({"index":0,"delay":1.5}),
        json!({"index":0,"network":42}),
        json!({"index":0,"app_id":"x\ny"}),
    ] {
        assert!(entries::update(&file, "autostart", &invalid).is_err());
    }
    let external = r#"spawn-at-startup "~/.local/bin/sorae" "startup" "invalid""#;
    assert_eq!(
        entries::read(external, "autostart").unwrap()[0]["readonly"],
        true
    );
    assert!(entries::update(external, "autostart", &json!({"index":0,"delete":true})).is_err());
}

#[test]
fn startup_alias_keeps_workspace_and_rejects_nested_helpers() {
    let file = entries::update(
        "",
        "autostart",
        &json!({"index":-1,"command":"kitty","workspace":"One","delay":5}),
    )
    .unwrap();
    assert!(file.contains("~/.local/bin/sorae"));
    let alias = file.replace("~/.local/bin/sorae", "~/.local/bin/hoshira");
    assert_eq!(
        entries::read(&alias, "autostart").unwrap(),
        entries::read(&file, "autostart").unwrap()
    );
    assert_eq!(startup::orphans("", &alias).unwrap()["One"], 1);
    for name in ["sorae", "hoshira"] {
        let cmd = json!([format!("~/.local/bin/{name}"), "startup", "{}"]);
        let nested = json!({"index":-1,"shell":false,"command":cmd.to_string()});
        assert!(entries::update("", "autostart", &nested).is_err());
        let invalid = format!(r#"spawn-at-startup "~/.local/bin/{name}" "startup" "invalid""#);
        assert_eq!(
            entries::read(&invalid, "autostart").unwrap()[0]["readonly"],
            true
        );
    }
}

#[test]
fn startup_references_checked_under_the_preset_lock() {
    let path = std::env::temp_dir().join(format!("sorae-reference-{}", std::process::id()));
    fs::DirBuilder::new().mode(0o700).create(&path).unwrap();
    let _dir = Stage(path.clone());
    fs::create_dir(path.join("cfg")).unwrap();
    let cfg = "include \"cfg/autostart.kdl\"\nworkspace \"One\"\n";
    fs::write(path.join(CONFIG), cfg).unwrap();
    let file = entries::update(
        "",
        "autostart",
        &json!({"index":-1,"command":"kitty","workspace":"One","enabled":false}),
    )
    .unwrap();
    fs::write(path.join(AUTOSTART), &file).unwrap();
    let stale = entries::update(&file, "autostart", &json!({"index":0,"workspace":"Two"})).unwrap();
    assert_eq!(
        commit(&path, AUTOSTART, &file, &stale).unwrap_err().code,
        "workspace"
    );
    for patch in [
        json!({"index":0,"name":"Two"}),
        json!({"index":0,"delete":true}),
    ] {
        let removed = entries::update(cfg, "workspaces", &patch).unwrap();
        assert_eq!(
            commit(&path, CONFIG, cfg, &removed).unwrap_err().code,
            "workspace"
        );
    }
    assert_eq!(read(&path.join(CONFIG)).unwrap(), cfg);
    assert_eq!(read(&path.join(AUTOSTART)).unwrap(), file);
}

#[test]
fn placement_does_not_orphan_desks_or_block_legacy_repairs() {
    let desk = "workspace \"One\"\n";
    let rule = "window-rule { open-on-workspace \"One\"; }\n";
    let keys = r#"binds { Mod+T { spawn "sorae" "open-app" "test" "--workspace" "One"; }; }"#;
    let mut files = BTreeMap::from([(CONFIG.to_string(), desk.to_string())]);
    assert!(check_placement(&files, RULES, rule).is_ok());
    assert!(check_placement(&files, RULES, &rule.replace("One", "Two")).is_err());
    for (file, body) in [(RULES, rule), (BINDS, keys)] {
        files.insert(file.to_owned(), body.to_owned());
        assert_eq!(
            check_placement(&files, CONFIG, "").unwrap_err().code,
            "workspace"
        );
        files.remove(file);
    }
    files.insert(CONFIG.into(), format!("{desk}{rule}"));
    assert!(check_placement(&files, CONFIG, rule).is_err());
    files.insert(CONFIG.into(), rule.into());
    assert!(check_placement(&files, CONFIG, "").is_ok());
}

#[test]
fn compound_conditions_roundtrip_and_keep_exceptions() {
    let source = r#"window-rule {
    match app-id="^bitwarden$"
    match app-id="^Bitwarden$" // keep
    exclude title="^Unlock$"
    open-floating true
}"#;
    let read = |s: &str| entries::read(s, "rules").unwrap()[0].clone();
    let update = |s: &str, p: Value| entries::update(s, "rules", &p);
    let initial = read(source);
    assert_eq!(initial["matches"].as_array().unwrap().len(), 2);
    let next = update(source, json!({"index":0,"floating":false})).unwrap();
    assert_eq!(next, source.replace("true", "false"));
    let patch = json!({
        "index":0,
        "matches":[{"app":"^bitwarden$"},{"app":"^Bitwarden$","title":"Vault"}],
        "excludes":[{"title":"^Unlock$"},{"app":"popup"}]
    });
    let next = update(&next, patch).unwrap();
    assert!(next.contains("// keep"));
    assert_eq!(read(&next)["matches"][1]["title"], "Vault");
    assert_eq!(read(&next)["excludes"][1]["app"], "popup");
    let last = update(
        &next,
        json!({"index":0,"matches":[{"title":"Vault"}],"excludes":[]}),
    )
    .unwrap();
    assert_eq!(read(&last)["matches"].as_array().unwrap().len(), 1);
    assert!(!last.contains("exclude"));
    for row in [
        json!({}),
        json!({"app":1}),
        json!({"title":"a","unknown":true}),
    ] {
        assert!(update(source, json!({"index":0,"matches":[row]})).is_err());
    }
    assert_eq!(
        read("window-rule { match is-floating=true; opacity 0.9; }")["readonly"],
        true
    );
}

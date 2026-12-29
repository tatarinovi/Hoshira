use super::*;

fn update(d: &mut Desktop, family: &str, data: Value) {
    d.apply(serde_json::from_value(json!({"event":family, "data":data})).unwrap());
}

fn workspaces() -> Value {
    json!([
        {"id":"ws-7","name":"2","named":true,"index":1,"output":"DP-1",
         "active":true,"focused":false,"focused_window":"A:F"},
        {"id":"ws-8","name":"1","named":false,"index":1,"output":"DP-2",
         "active":true,"focused":true,"focused_window":"B-1"},
        {"id":"ws-9","index":null,"output":null,"active":false,"focused":false}
    ])
}

fn windows() -> Value {
    json!([
        {"id":"B-1","workspace":"ws-8","active":false,"focused":true,"output":"DP-2"},
        {"id":"A:F","workspace":"ws-7","active":true,"focused":true,"output":"DP-1",
         "x":-1250,"y":75,"w":300,"h":200,"fullscreen":false,"windowed_fullscreen":true},
        {"id":"","workspace":"ws-7"},
        {"id":"scratchpad","workspace":""},
        {"id":"late","workspace":"ws-10"}
    ])
}

fn populated() -> Desktop {
    let mut d = Desktop::default();
    update(&mut d, "windows", windows());
    assert!(!d.ready());
    update(&mut d, "workspaces", workspaces());
    assert!(d.ready());
    d
}

#[test]
fn same_index_two_outputs_and_local_vs_global_focus() {
    let d = populated();
    let snapshot = d.snapshot();
    let spaces = &snapshot["workspaces"];
    let windows = &snapshot["windows"];
    assert_eq!(spaces.as_array().unwrap().len(), 2);
    assert_eq!(windows.as_array().unwrap().len(), 2);
    assert_eq!(spaces[0]["name"], "2");
    assert!(spaces[1]["name"].is_null());
    assert_eq!(spaces[0]["focused"], true);
    assert_eq!(spaces[1]["focused"], false);
    assert_eq!(spaces[1]["active"], true);
    assert_eq!(windows[0]["focused"], false);
    assert_eq!(windows[1]["focused"], true);
    assert_eq!(windows[1]["native_id"], "A:F");
    assert_eq!(windows[1]["workspace"], spaces[0]["id"]);
    assert_eq!(spaces[0]["active_window"], windows[1]["id"]);
    assert_eq!(snapshot["recent_windows"][0], windows[1]["id"]);
    assert_eq!(snapshot["casts_ready"], false);
    assert!(snapshot["keyboard"].is_null());
}

#[test]
fn whole_snapshots_revoke_ids_and_resolve_late_workspaces() {
    let mut d = populated();
    let old = d.snapshot();
    let id = old["windows"][1]["id"].as_str().unwrap().parse().unwrap();
    assert_eq!(d.window_target(id), Some("A:F"));
    let mut rows = workspaces();
    rows[0]["id"] = json!("ws-10");
    update(&mut d, "workspaces", rows);
    assert_eq!(d.window_target(id), None);
    assert_eq!(d.snapshot()["windows"][1]["native_id"], "late");
    update(&mut d, "workspaces", workspaces());
    assert_ne!(
        old["workspaces"][0]["id"],
        d.snapshot()["workspaces"][0]["id"]
    );
    assert_eq!(d.window_target(id), Some("A:F"));
    update(&mut d, "windows", json!([]));
    assert!(d.snapshot()["workspaces"][0]["active_window"].is_null());
    update(&mut d, "windows", windows());
    assert_eq!(d.window_target(id), None);
    assert_eq!(populated().window_target(id), None);
}

#[test]
fn overview_and_exclusive_layers_suspend_activation_and_recents() {
    let mut d = populated();
    let before = d.snapshot()["recent_windows"].clone();
    update(&mut d, "overview", json!({"open":true,"mode":"spread"}));
    let mut rows = windows();
    rows[0]["active"] = json!(true);
    rows[1]["active"] = json!(false);
    update(&mut d, "windows", rows);
    assert_eq!(d.snapshot()["windows"][0]["focused"], false);
    update(&mut d, "layers", json!([{"focused":true}]));
    update(&mut d, "overview", json!({"open":false}));
    assert_eq!(d.snapshot()["recent_windows"], before);
    assert_eq!(d.snapshot()["windows"][0]["focused"], false);
    update(&mut d, "layers", json!([]));
    assert_eq!(d.snapshot()["recent_windows"][0], before[1]);
    assert_eq!(d.snapshot()["windows"][0]["focused"], true);
}

#[test]
fn perches_are_clipped_output_local_and_cleared_on_hotplug() {
    let mut d = populated();
    update(
        &mut d,
        "outputs",
        json!([{"name":"DP-1","active_workspace":"ws-7","scale":1.25,
        "position":{"x":-1200,"y":50},"logical_size":{"width":1200,"height":900}}]),
    );
    assert_eq!(
        d.snapshot()["perches"]["DP-1"],
        json!({
            "x":0,"y":25,"width":250,"height":200,"fullscreen":false
        })
    );
    let mut rows = windows();
    rows[1]["fullscreen"] = json!(true);
    update(&mut d, "windows", rows.clone());
    assert_eq!(d.snapshot()["perches"]["DP-1"]["fullscreen"], true);
    rows[1]["x"] = json!(500);
    update(&mut d, "windows", rows);
    assert_eq!(d.snapshot()["perches"], json!({}));
    update(&mut d, "windows", windows());
    update(&mut d, "outputs", json!([]));
    assert_eq!(d.snapshot()["perches"], json!({}));
}

#[test]
fn workspace_actions_recheck_location_and_avoid_toggle() {
    let mut rows: Vec<Workspace> = serde_json::from_value(workspaces()).unwrap();
    let target = rows[0].clone();
    assert_eq!(
        workspace_request(&target, &rows, false).unwrap(),
        Some(json!({
            "cmd":"action","action":"workspace-switch","workspace":1,"output":"DP-1"
        }))
    );
    assert_eq!(
        workspace_request(&target, &rows, true).unwrap(),
        Some(json!({
            "cmd":"workspace-activate","args":["ws-7","DP-1"]
        }))
    );
    rows[0].focused = true;
    assert!(workspace_request(&target, &rows, false).unwrap().is_none());
    rows[0].index = Some(2);
    assert!(workspace_request(&target, &rows, false).is_err());
    rows[0].index = Some(1);
    rows[0].output = Some("DP-3".into());
    assert!(workspace_request(&target, &rows, true).is_err());
}

#[test]
fn next_wraps_but_direct_selection_is_one_based_and_optional() {
    let capabilities = Capabilities::from_actions(&json!([{"name":"keyboard-layout-set"}]));
    let mut d = Desktop::new(capabilities);
    update(
        &mut d,
        "keyboard_layout",
        json!({"names":["de","fr","ru"],"current_index":2}),
    );
    assert_eq!(d.snapshot()["keyboard"], "ru");
    assert_eq!(d.snapshot()["keyboard_can_set"], true);
    assert_eq!(
        layout_request(&d.keyboard, 0, false).unwrap().unwrap()["action"],
        "keyboard-layout-next"
    );
    assert_eq!(
        layout_request(&d.keyboard, 1, false).unwrap_err().code,
        "unsupported"
    );
    assert_eq!(
        layout_request(&d.keyboard, 1, true).unwrap(),
        Some(json!({
            "cmd":"action","action":"keyboard-layout-set","index":2
        }))
    );
    assert!(layout_request(&d.keyboard, 3, true).is_err());
    update(&mut d, "keyboard_layout", Value::Null);
    assert!(d.snapshot()["keyboard"].is_null());
    assert!(layout_request(&d.keyboard, 0, true).is_err());
}

#[test]
fn framing_handles_fragmentation_and_rejects_truncated_lines() {
    let bytes = b"{\"ok\":1}\n{\"ok\":null}\n{\"ok\":2}";
    let mut reader = BufReader::with_capacity(2, bytes.as_slice());
    assert_eq!(read_frame::<Value>(&mut reader).unwrap()["ok"], 1);
    assert_eq!(
        read_frame::<Value>(&mut reader).unwrap(),
        json!({"ok":null})
    );
    assert!(read_frame::<Value>(&mut reader).is_err());
}

#[test]
fn extension_events_do_not_reset_the_snapshot() {
    let mut d = populated();
    let before = d.snapshot();
    let extra = json!({"event":"future_family","data":{"nested":[1,2]}});
    assert!(!d.apply(serde_json::from_value(extra).unwrap()));
    assert_eq!(d.snapshot(), before);
    assert!(serde_json::from_value::<Event>(json!({"err":"unknown subscription event"})).is_err());
    assert!(serde_json::from_value::<Event>(json!({"event":"windows","data":null})).is_err());
}

#[test]
fn missing_keyboard_and_unattached_workspaces_do_not_block_startup() {
    let mut d = Desktop::default();
    update(
        &mut d,
        "workspaces",
        json!([{"id":"ws-1","output":null,"index":null,"active":false,"focused":false}]),
    );
    assert!(!d.ready());
    update(&mut d, "windows", json!([]));
    assert!(d.ready());
    let snapshot = d.snapshot();
    assert_eq!(snapshot["workspaces"], json!([]));
    assert_eq!(snapshot["keyboard_layouts"], json!([]));
    assert_eq!(snapshot["keyboard_can_set"], false);
}

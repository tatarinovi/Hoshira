use crate::config::{Error, Result};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::{BTreeMap, BTreeSet};

#[derive(Clone, Copy, Debug, Deserialize, Serialize, PartialEq, Eq, PartialOrd, Ord)]
#[serde(rename_all = "snake_case")]
pub enum Zone {
    TopLeft,
    TopMidleft,
    TopCenter,
    TopMidright,
    TopRight,
    BottomLeft,
    BottomCenter,
    BottomRight,
}

#[derive(Clone, Copy, Debug, Deserialize, Serialize, PartialEq, Eq, PartialOrd, Ord)]
#[serde(rename_all = "snake_case")]
pub enum Module {
    Start,
    Clock,
    Player,
    Weather,
    Activities,
    Workspaces,
    Island,
    Tasks,
    Tray,
    Indicators,
    Keyboard,
    StatusIcons,
    AiUsage,
    Control,
    Wifi,
    Wired,
    Offline,
    Bluetooth,
    Monitor,
    Mic,
    Sound,
    Battery,
    Bell,
    Notifications,
}

type Layout = BTreeMap<Zone, Vec<Module>>;
pub type Layouts = BTreeMap<String, Layout>;

pub fn defaults() -> Layouts {
    use Module::*;
    use Zone::*;
    Layouts::from([(
        "*".into(),
        Layout::from([
            (TopLeft, vec![Workspaces]),
            (TopCenter, vec![Island]),
            (
                TopRight,
                vec![Tray, Keyboard, StatusIcons, AiUsage, Control],
            ),
            (BottomCenter, vec![Tasks]),
            (BottomRight, vec![Notifications]),
        ]),
    )])
}

// Only migrate saved profiles. A missing module in an edited layout means hidden.
pub fn add_ai_usage(layouts: &mut Layouts) {
    use Module::*;
    for layout in layouts.values_mut() {
        if layout.values().any(|modules| modules.contains(&AiUsage)) {
            continue;
        }
        for modules in layout.values_mut() {
            if let Some(index) = modules.iter().position(|m| *m == Indicators) {
                // Keep legacy visibility and order handled by PanelLayout.expand.
                modules.splice(index..=index, [Keyboard, StatusIcons, AiUsage, Control]);
            } else if let Some(index) = modules.iter().position(|m| *m == Control) {
                modules.insert(index, AiUsage);
            }
        }
    }
}

// Keep the API 45 preset fixed. A custom layout may intentionally hide any module.
fn old_line_preset() -> Layout {
    use Module::*;
    use Zone::*;
    Layout::from([
        (TopLeft, vec![Start, Workspaces]),
        (TopCenter, vec![Clock]),
        (
            TopRight,
            vec![
                Player,
                Tray,
                Keyboard,
                AiUsage,
                Mic,
                Monitor,
                Wifi,
                Wired,
                Offline,
                Bluetooth,
                Sound,
                Battery,
                Control,
                Notifications,
                Bell,
            ],
        ),
    ])
}

fn line_preset() -> Layout {
    use Module::*;
    use Zone::*;
    let mut layout = old_line_preset();
    layout.insert(TopMidleft, vec![Weather, Activities]);
    layout.insert(TopMidright, vec![Player]);
    if let Some(right) = layout.get_mut(&TopRight) {
        right.retain(|module| *module != Player);
    }
    layout
}

pub fn line_defaults() -> Layouts {
    Layouts::from([("*".into(), line_preset())])
}

pub fn upgrade_line(layouts: &mut Layouts) {
    let old = old_line_preset();
    for layout in layouts.values_mut() {
        if *layout == old {
            *layout = line_preset();
        }
    }
}

// An explicit return to the old preset must survive the next restart.
pub fn preserve_line_choice(layouts: &mut Layouts) {
    let old = old_line_preset();
    for layout in layouts.values_mut() {
        if *layout == old {
            layout.insert(Zone::TopMidleft, vec![]);
            layout.insert(Zone::TopMidright, vec![]);
        }
    }
}

pub fn validate(layouts: &Layouts) -> Result<()> {
    validate_mode(layouts, false)
}

pub fn validate_line(layouts: &Layouts) -> Result<()> {
    validate_mode(layouts, true)
}

fn validate_mode(layouts: &Layouts, line: bool) -> Result<()> {
    if !layouts.contains_key("*") || layouts.len() > 17 {
        return Err(Error::new(
            "invalid_value",
            "Expected '*' and up to 16 output overrides",
        ));
    }
    for (output, layout) in layouts {
        if output.is_empty() || output.len() > 80 || output.chars().any(char::is_control) {
            return Err(Error::new("invalid_value", "Invalid output name"));
        }
        for zone in layout.keys() {
            let allowed = match zone {
                Zone::TopMidleft | Zone::TopMidright => line,
                Zone::BottomLeft | Zone::BottomCenter | Zone::BottomRight => !line,
                _ => true,
            };
            if !allowed {
                return Err(Error::new(
                    "invalid_value",
                    "Zone unavailable in this panel mode",
                ));
            }
        }
        let mut seen = BTreeSet::new();
        for module in layout.values().flatten() {
            if match module {
                Module::Start
                | Module::Clock
                | Module::Player
                | Module::Weather
                | Module::Activities => !line,
                Module::Island | Module::Tasks => line,
                _ => false,
            } {
                return Err(Error::new(
                    "invalid_value",
                    "Module unavailable in this panel mode",
                ));
            }
            if !seen.insert(module) {
                return Err(Error::new(
                    "invalid_value",
                    "A module can appear only once per output",
                ));
            }
        }
        use Module::*;
        let combined = seen.contains(&Indicators);
        let grouped = seen.contains(&StatusIcons);
        let individual = seen.iter().any(|module| {
            matches!(
                module,
                Wifi | Wired | Offline | Bluetooth | Monitor | Mic | Sound | Battery | Bell
            )
        });
        if (combined && (grouped || seen.contains(&Keyboard) || seen.contains(&Control)))
            || ((combined || grouped) && individual)
        {
            return Err(Error::new("invalid_value", "Overlapping indicator modules"));
        }
    }
    Ok(())
}

// Leave malformed or conflicting legacy data intact for typed deserialization to reject.
fn legacy(value: &Value) -> Option<Value> {
    let fields = value.as_object()?;
    if !fields.contains_key("clock") {
        return None;
    }
    let mut fields = fields.clone();
    let occupied = fields.values().any(|v| v == "top_right");
    fields
        .entry("tray")
        .or_insert(if occupied { "hidden" } else { "top_right" }.into());
    let free = !fields.values().any(|v| v == "bottom_right") && fields["tray"] != "hidden";
    fields
        .entry("notifications")
        .or_insert(if free { "bottom_right" } else { "hidden" }.into());
    if fields.len() != 5 {
        return None;
    }
    let mut result = serde_json::Map::new();
    for key in ["clock", "workspaces", "tasks", "tray", "notifications"] {
        let zone = fields.get(key)?.as_str()?;
        if zone == "hidden" {
            continue;
        }
        let modules = match key {
            "clock" => serde_json::json!(["island"]),
            "tray" => serde_json::json!(["tray", "indicators"]),
            _ => serde_json::json!([key]),
        };
        if result.insert(zone.to_owned(), modules).is_some() {
            return None;
        }
    }
    Some(Value::Object(result))
}

pub fn upgrade(value: &mut Value) {
    if let Some(layouts) = value.as_object_mut() {
        for layout in layouts.values_mut() {
            if let Some(converted) = legacy(layout) {
                *layout = converted;
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn individual_status_icons_round_trip_with_other_output_presets() {
        let value = json!({
            "*": {"top_right": ["tray", "indicators"]},
            "DP-1": {"top_right": ["control", "keyboard", "status_icons"]},
            "DP-2": {
                "top_left": ["wifi", "control", "bluetooth", "monitor", "mic"],
                "bottom_right": ["sound", "wired", "offline", "notifications", "bell", "battery"]
            }
        });
        let layouts: Layouts = serde_json::from_value(value.clone()).unwrap();
        validate(&layouts).unwrap();
        assert_eq!(json!(layouts), value);
    }

    #[test]
    fn no_overlapping_groups_across_zones() {
        for group in ["indicators", "status_icons"] {
            for icon in [
                "wifi",
                "wired",
                "offline",
                "bluetooth",
                "monitor",
                "mic",
                "sound",
                "battery",
                "bell",
            ] {
                let layouts: Layouts = serde_json::from_value(json!({
                    "*": {"top_left": [group], "bottom_right": [icon]}
                }))
                .unwrap();
                assert!(validate(&layouts).is_err(), "{group} with {icon}");
            }
        }
    }

    #[test]
    fn legacy_defaults_and_repeated_upgrade() {
        let mut layouts =
            json!({"*":{"clock":"top_center","tasks":"bottom_center","workspaces":"top_left"}});
        upgrade(&mut layouts);
        upgrade(&mut layouts);
        let mut layouts: Layouts = serde_json::from_value(layouts).unwrap();
        validate(&layouts).unwrap();
        add_ai_usage(&mut layouts);
        add_ai_usage(&mut layouts);
        assert_eq!(layouts, defaults());
    }
}

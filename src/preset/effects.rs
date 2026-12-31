//! Settings shared with Niri and Biri-only window movement.
mod filters;
mod motion;
use super::{Node, commit, conflict, parse, revision, root, snapshot, unsupported};
use crate::config::{Error, Result};
use crate::i18n as tr;
use serde_json::{Value, json};
use std::process::Command;

const FILE: &str = "cfg/animation.kdl";

pub(crate) fn biri() -> bool {
    let Some(pid) = std::env::var("NIRI_SOCKET").ok().and_then(|s| {
        s.strip_suffix(".sock")?
            .rsplit('.')
            .next()?
            .parse::<u32>()
            .ok()
    }) else {
        return false;
    };
    let Ok(path) = std::fs::read_link(format!("/proc/{pid}/exe")) else {
        return false;
    };
    let Ok(owner) = Command::new("pacman").arg("-Qqo").arg(&path).output() else {
        return false;
    };
    if !owner.status.success()
        || !matches!(
            String::from_utf8_lossy(&owner.stdout).trim(),
            "biri" | "biri-bin" | "biri-git"
        )
    {
        return false;
    }
    let Ok(out) = Command::new("niri")
        .args(["msg", "--json", "version"])
        .output()
    else {
        return false;
    };
    let Ok(info) = serde_json::from_slice::<Value>(&out.stdout) else {
        return false;
    };
    out.status.success() && info["cli"].is_string() && info["cli"] == info["compositor"]
}

struct OptionSpec(&'static str, &'static [&'static str], f64, f64, f64);
const OPTIONS: &[OptionSpec] = &[
    OptionSpec("speed", &["animations", "slowdown"], 1., 0.2, 3.),
    OptionSpec("blur", &["blur", "offset"], 3., 0., 12.),
    OptionSpec(
        "elastic",
        &["animations", "window-movement", "drag-physics", "enable"],
        0.,
        0.,
        1.,
    ),
    OptionSpec(
        "stiffness",
        &["animations", "window-movement", "drag-physics", "stiffness"],
        36.,
        10.,
        150.,
    ),
    OptionSpec(
        "damping",
        &["animations", "window-movement", "drag-physics", "damping"],
        6.5,
        1.,
        25.,
    ),
    OptionSpec(
        "coupling",
        &["animations", "window-movement", "drag-physics", "coupling"],
        100.,
        0.,
        500.,
    ),
    OptionSpec(
        "pointer",
        &[
            "animations",
            "window-movement",
            "drag-physics",
            "pointer-response",
        ],
        2.,
        0.,
        10.,
    ),
    OptionSpec(
        "pull",
        &[
            "animations",
            "window-movement",
            "drag-physics",
            "downward-pull",
        ],
        0.,
        0.,
        50.,
    ),
    OptionSpec(
        "gain",
        &[
            "animations",
            "window-movement",
            "drag-physics",
            "motion-gain",
        ],
        8.,
        0.,
        32.,
    ),
    OptionSpec(
        "decay",
        &["animations", "window-movement", "drag-physics", "decay"],
        2.8,
        0.,
        30.,
    ),
];

fn lookup<'a, 'b>(mut node: &'b Node<'a>, path: &[&str]) -> Result<Option<&'b Node<'a>>> {
    for name in path {
        let Some(next) = node.single(name)? else {
            return Ok(None);
        };
        node = next;
    }
    Ok(Some(node))
}

fn describe(text: &str, biri: bool) -> Result<Value> {
    let tree = parse(text)?;
    let mut data = json!({"ok":true,"v":1,"biri":biri,"revision":revision(text)});
    for &OptionSpec(key, path, default, ..) in &OPTIONS[..if biri { OPTIONS.len() } else { 2 }] {
        let value = if let Some(node) = lookup(&tree, path)? {
            let [arg] = node.args.as_slice() else {
                return Err(unsupported());
            };
            match &text[arg.clone()] {
                "true" => 1.,
                "false" => 0.,
                raw => raw.parse().map_err(|_| unsupported())?,
            }
        } else if key == "elastic" && lookup(&tree, &path[..3])?.is_some() {
            1.
        } else {
            default
        };
        data[key] = json!(value);
    }
    data["animations"] = motion::data(text)?;
    data["motion_enabled"] = json!(lookup(&tree, &["animations", "off"])?.is_none());
    data["motion_controls"] = motion::controls(text, biri)?;
    if biri {
        data["filters"] = filters::data(text)?;
    }
    Ok(data)
}

fn update(text: &str, key: &str, value: &str, biri: bool) -> Result<String> {
    if key == "motion" {
        return motion::batch(text, value, biri);
    }
    if let Some(name) = key.strip_prefix("animation.") {
        return motion::update(text, name, value);
    }
    if key == "filters" && biri {
        return filters::update(text, value);
    }
    let invalid = || Error::new("invalid_value", tr::EFFECTS_INVALID_PARAMETER);
    let &OptionSpec(_, path, _, min, max) = OPTIONS[..if biri { OPTIONS.len() } else { 2 }]
        .iter()
        .find(|x| x.0 == key)
        .ok_or_else(invalid)?;
    let number: f64 = value.parse().map_err(|_| invalid())?;
    if !(min..=max).contains(&number) {
        return Err(invalid());
    }
    let value = if key == "elastic" {
        match number {
            0. => "false".to_owned(),
            1. => "true".to_owned(),
            _ => return Err(invalid()),
        }
    } else {
        number.to_string()
    };
    let mut next = text.to_owned();
    let tree = parse(text)?;
    let mut parent = &tree;
    for (i, name) in path.iter().enumerate() {
        if let Some(node) = parent.single(name)? {
            parent = node;
            continue;
        }
        let (at, indent) = if i == 0 {
            (text.len(), "")
        } else {
            let end = parent.body()?.end;
            let start = text[..end].rfind('\n').map_or(0, |p| p + 1);
            if text[start..end].trim().is_empty() {
                (start, &text[start..end])
            } else {
                (end, "")
            }
        };
        let base = if i == 0 {
            String::new()
        } else {
            format!("{indent}    ")
        };
        let mut line = format!("{} {value}", path.last().unwrap());
        for (depth, part) in path[i..].iter().enumerate().rev().skip(1) {
            let pad = format!("{base}{}", "    ".repeat(depth));
            line = format!("{part} {{\n{pad}    {line}\n{pad}}}");
        }
        let prefix = if at > 0 && !text[..at].ends_with('\n') {
            "\n"
        } else {
            ""
        };
        next.insert_str(at, &format!("{prefix}{base}{line}\n"));
        return Ok(next);
    }
    let [arg] = parent.args.as_slice() else {
        return Err(unsupported());
    };
    next.replace_range(arg.clone(), &value);
    Ok(next)
}

pub(crate) fn run(args: &[&str]) -> Result<Value> {
    let fork = biri();
    if args == ["detect"] {
        return Ok(json!({"ok":true,"v":1,"biri":fork}));
    }
    let root = root()?;
    let old = &snapshot(&root, FILE)?[FILE];
    match args {
        ["get"] => describe(old, fork),
        ["set", expected, key, value] => {
            if revision(old) != *expected {
                return Err(conflict());
            }
            let new = update(old, key, value, fork)?;
            let response = describe(&new, fork)?;
            commit(&root, FILE, old, &new)?;
            Ok(response)
        }
        _ => Err(Error::new("usage", "effects detect|get|set REV KEY VALUE")),
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn restrict_extensions_and_preserve_movement() {
        let old = "animations { window-movement { spring stiffness=800; }; }\n";
        assert!(update(old, "elastic", "1", false).is_err());
        let next = update(old, "elastic", "1", true).unwrap();
        assert!(next.contains("spring stiffness=800;"));
        let next = update(&next, "damping", "9.5", true).unwrap();
        assert_eq!(describe(&next, true).unwrap()["damping"], 9.5);
        assert!(describe(&next, false).unwrap().get("elastic").is_none());
        assert!(update(old, "blur", "NaN", true).is_err());
    }
}

//! Constrain the raw source before any scaling, chroma conversion or encoding.
use super::{Error, Result, Value, failure};
use std::process::Command;

#[derive(Debug, PartialEq)]
pub(super) struct Region {
    pub(super) size: [u64; 2],
    // Bounds are half-open in physical pixels of the transformed output.
    x: [u64; 2],
    y: [u64; 2],
}

fn invalid() -> Error {
    Error::new(
        "invalid_value",
        "Проверьте границы области и размеры выбранного монитора",
    )
}

fn axis(
    start: u64,
    length: u64,
    canvas: u64,
    physical: u64,
    scale: f64,
    even: bool,
) -> Result<[u64; 2]> {
    let end = start.checked_add(length).ok_or_else(invalid)?;
    if !(1..=65536).contains(&canvas)
        || end > canvas
        || length == 0
        || !(1..=16384).contains(&physical)
        || !scale.is_finite()
        || scale <= 0.0
        || (canvas as f64 * scale - physical as f64).abs() > scale + 0.001
    {
        return Err(invalid());
    }
    // Logical extents may be rounded. Take only pixels fully contained in
    // both the fractional-scale mapping and the exact canvas-size mapping.
    let lo = (start * physical)
        .div_ceil(canvas)
        .max((start as f64 * scale).ceil() as u64);
    let hi = (end * physical / canvas).min((end as f64 * scale).floor() as u64);
    let mut width = hi.checked_sub(lo).ok_or_else(invalid)?;
    if even {
        width -= width % 2;
    }
    if width == 0 {
        return Err(invalid());
    }
    Ok([lo, lo + width])
}

fn read(command: &str, args: &[&str]) -> Result<Value> {
    let out = Command::new(command).args(args).output()?;
    if !out.status.success() {
        return Err(failure("Не удалось проверить источник захвата"));
    }
    serde_json::from_slice(&out.stdout).map_err(failure)
}

fn output(target: &str) -> Result<Value> {
    if !crate::compositor::umbriel() {
        return Ok(crate::niri::query("Outputs")?[target].clone());
    }
    let outputs = crate::umbriel::query("outputs")?;
    let row = outputs
        .as_array()
        .and_then(|rows| {
            rows.iter()
                .find(|o| o["name"] == target && o["enabled"] == true && o["powered"] == true)
        })
        .ok_or_else(invalid)?;
    let mode = row["modes"]
        .as_array()
        .and_then(|m| m.iter().position(|m| m["current"] == true))
        .ok_or_else(invalid)?;
    Ok(serde_json::json!({
        "logical":{
            "width":row["logical_size"]["width"],
            "height":row["logical_size"]["height"],
            "scale":row["scale"], "transform":row["transform"]
        },
        "current_mode":mode, "modes":row["modes"]
    }))
}

impl Region {
    pub(super) fn screen(target: &str) -> Result<Self> {
        let output = &output(target)?;
        let logical = &output["logical"];
        let w = logical["width"].as_u64().ok_or_else(invalid)?;
        let h = logical["height"].as_u64().ok_or_else(invalid)?;
        let mut frame = Self::geometry(output, [0, 0, w, h, w, h], false)?;
        frame.x[1] = frame.size[0];
        frame.y[1] = frame.size[1];
        Ok(frame)
    }

    pub(super) fn resolve(target: &str, args: &[&str], video: bool) -> Result<Self> {
        if target.is_empty() || target == "@window" {
            return Err(invalid());
        }
        let mut values = [0; 6];
        if args.len() != values.len() {
            return Err(invalid());
        }
        for (number, raw) in values.iter_mut().zip(args) {
            *number = raw.parse::<u64>().map_err(|_| invalid())?;
        }
        Self::geometry(&output(target)?, values, video)
    }

    fn geometry(output: &Value, [x, y, w, h, cw, ch]: [u64; 6], video: bool) -> Result<Self> {
        let logical = &output["logical"];
        if logical["width"] != cw || logical["height"] != ch {
            return Err(failure(
                "Экран отключён или изменился. Выберите область заново.",
            ));
        }
        let scale = logical["scale"].as_f64().ok_or_else(invalid)?;
        let index = output["current_mode"].as_u64().ok_or_else(invalid)?;
        let mode = &output["modes"][index as usize];
        let mut size = [
            mode["width"].as_u64().ok_or_else(invalid)?,
            mode["height"].as_u64().ok_or_else(invalid)?,
        ];
        match logical["transform"]
            .as_str()
            .ok_or_else(invalid)?
            .to_ascii_lowercase()
            .replace(['_', '-'], "")
            .as_str()
        {
            "normal" | "180" | "flipped" | "flipped180" => {}
            "90" | "270" | "flipped90" | "flipped270" => size.swap(0, 1),
            _ => return Err(invalid()),
        }
        Ok(Self {
            size,
            x: axis(x, w, cw, size[0], scale, video)?,
            y: axis(y, h, ch, size[1], scale, video)?,
        })
    }

    pub(super) fn serial(&self, target: &str, session: u64, stream: u64, node: u32) -> Result<u64> {
        // Numeric node ids can be recycled. Pin this capture to the serial,
        // then make sure Niri still owns this exact stream on this output.
        let info = read("pw-dump", &[&node.to_string()])?;
        let source = &info
            .as_array()
            .and_then(|list| list.iter().find(|row| row["id"] == node))
            .ok_or_else(|| failure("Нет узла PipeWire"))?["info"];
        let props = &source["props"];
        let format = source
            .pointer("/params/EnumFormat/0/size")
            .ok_or_else(invalid)?;
        if props["object.id"] != node
            || props["media.name"] != "niri-screen-cast-src"
            || format["width"] != self.size[0]
            || format["height"] != self.size[1]
        {
            return Err(failure("Размер потока не совпадает с разрешением монитора"));
        }
        let casts = crate::niri::query("Casts")?;
        if !casts.as_array().is_some_and(|list| {
            list.iter().any(|c| {
                c["session_id"] == session
                    && c["stream_id"] == stream
                    && c["kind"] == "PipeWire"
                    && c["pw_node_id"] == node
                    && c["target"]["Output"]["name"] == target
                    && c["is_dynamic_target"] == false
            })
        }) {
            return Err(failure("Источник захвата изменился"));
        }
        props["object.serial"].as_u64().ok_or_else(invalid)
    }

    pub(super) fn apply(&self, cmd: &mut Command) {
        let [w, h] = self.size;
        let [left, x2] = self.x;
        let [top, y2] = self.y;
        cmd.args([
            "!",
            &format!("video/x-raw,width={w},height={h}"),
            "!",
            "videoconvert",
            "!",
            "video/x-raw,format=RGB",
            "!",
            "videocrop",
            &format!("left={left}"),
            &format!("top={top}"),
            &format!("right={}", w - x2),
            &format!("bottom={}", h - y2),
            "!",
            &format!("video/x-raw,width={},height={}", x2 - left, y2 - top),
        ]);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    #[test]
    fn inward_rounding_and_rotation() {
        let output = json!({"logical":{"width":800,"height":600,"scale":1.25,"transform":"Flipped90"},"current_mode":0,"modes":[{"width":750,"height":1000}]});
        let shot = Region::geometry(&output, [1, 3, 100, 100, 800, 600], false).unwrap();
        assert_eq!(shot.size, [1000, 750]);
        assert_eq!(shot.x, [2, 126]);
        assert_eq!(shot.y, [4, 128]);
        assert_eq!(axis(0, 101, 800, 1000, 1.25, true).unwrap(), [0, 126]);
        assert_eq!(axis(0, 102, 800, 1000, 1.25, true).unwrap(), [0, 126]);
        assert!(Region::geometry(&output, [0, 0, 800, 600, 801, 600], true).is_err());
    }
    #[test]
    fn rejects_invalid_bounds() {
        for (x, w) in [(0, 0), (0, 1), (u64::MAX, 1), (790, 11), (0, u64::MAX)] {
            assert!(axis(x, w, 800, 800, 1., true).is_err());
        }
        assert!(axis(0, 33, 800, 1024, 1., false).is_err());
    }
}

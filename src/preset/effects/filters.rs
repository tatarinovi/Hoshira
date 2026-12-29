//! Own only our generated static colour transforms. Never overwrite user shaders.
use super::{Error, Result, Value, parse, unsupported};
use serde::{Deserialize, Serialize};

const START: &str = "// Hoshira filters ";
const END: &str = "// End Hoshira filters\n";

#[derive(Default, Debug, PartialEq, Clone, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
enum Filter {
    #[default]
    Off,
    Mono,
    Vivid,
    Invert,
    Warm,
}
impl Filter {
    fn source(&self, kelvin: u16) -> String {
        let transform = match self {
            Self::Mono => "s.rgb = vec3(dot(s.rgb,vec3(0.299,0.587,0.114)));".to_string(),
            Self::Vivid => {
                "s.rgb = clamp(mix(vec3(dot(s.rgb,vec3(0.299,0.587,0.114))),s.rgb,1.35),0.0,1.0);"
                    .into()
            }
            Self::Invert => "s.rgb = vec3(s.a) - s.rgb;".into(),
            Self::Warm => {
                // Relative warm white point, normalised at 6500 K.
                let t = kelvin as f64 / 100.;
                let green = (99.4708025861 * t.ln() - 161.1195681661) / 254.11;
                let blue = (138.5177312231 * (t - 10.).ln() - 305.0447927307) / 250.04;
                format!(
                    "s.rgb *= vec3(1.0,{:.5},{:.5});",
                    green.min(1.),
                    blue.min(1.)
                )
            }
            Self::Off => return String::new(),
        };
        format!(
            "vec4 global_color(vec3 c) {{ vec4 s = tex2D_screen(c.xy); {transform} return s; }}"
        )
    }
}

#[derive(Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Filters {
    display: Filter,
    kelvin: u16,
    app: String,
    window: Filter,
}
impl Default for Filters {
    fn default() -> Self {
        Self {
            display: Filter::Off,
            kelvin: 4000,
            app: String::new(),
            window: Filter::Off,
        }
    }
}
impl Filters {
    fn block(&self) -> Result<String> {
        if !(2500..=6500).contains(&self.kelvin)
            || self.app.len() > 128
            || !self
                .app
                .bytes()
                .all(|c| c.is_ascii_alphanumeric() || b"._-".contains(&c))
            || (self.window != Filter::Off && self.app.is_empty())
        {
            return Err(Error::new(
                "invalid_value",
                "Укажите идентификатор приложения и температуру 2500–6500 К",
            ));
        }
        if *self == Self::default() {
            return Ok(String::new());
        }
        let mut block = format!("{START}{}\n", serde_json::to_string(self).unwrap());
        if self.display != Filter::Off {
            block.push_str(&format!(
                "global-shader {{\n    enable\n    source \"{}\"\n}}\n",
                self.display.source(self.kelvin)
            ));
        }
        if self.window != Filter::Off {
            let id = self.app.replace('.', "[.]");
            block.push_str(&format!("window-rule {{\n    match app-id=\"^{id}$\"\n    shader {{\n        source \"{}\"\n    }}\n}}\n",self.window.source(self.kelvin)));
        }
        block.push_str(END);
        Ok(block)
    }
}
pub(super) fn read(text: &str) -> Result<Filters> {
    let Some((head, tail)) = text.split_once(START) else {
        return Ok(Filters::default());
    };
    let value: Filters = serde_json::from_str(tail.lines().next().ok_or_else(unsupported)?)
        .map_err(|_| unsupported())?;
    let block = value.block()?;
    if block.is_empty()
        || (!head.is_empty() && !head.ends_with('\n'))
        || !text[head.len()..].starts_with(&block)
        || tail.contains(START)
    {
        return Err(Error::new(
            "conflict",
            "Блок фильтров изменён вручную. Сохранение отменено.",
        ));
    }
    Ok(value)
}
pub(super) fn update(text: &str, raw: &str) -> Result<String> {
    let current = read(text)?;
    let next: Filters = serde_json::from_str(raw).map_err(|e| Error::new("invalid_value", e))?;
    let mut rest = text.replacen(&current.block()?, "", 1);
    if next.display != Filter::Off && parse(&rest)?.single("global-shader")?.is_some() {
        return Err(Error::new(
            "conflict",
            "В файле уже есть свой глобальный шейдер",
        ));
    }
    if !rest.is_empty() && !rest.ends_with('\n') {
        rest.push('\n');
    }
    rest.push_str(&next.block()?);
    Ok(rest)
}
pub(super) fn data(text: &str) -> Result<Value> {
    serde_json::to_value(read(text)?).map_err(|_| unsupported())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn guarded_filters() {
        let a = r#"{"display":"warm","kelvin":3800,"app":"org.example.App","window":"mono"}"#;
        let text = update("// test\n", a).unwrap();
        assert_eq!(update(&text, a).unwrap(), text);
        assert!(update(&text.replace("enable", "// enable"), a).is_err());
        assert!(update("global-shader { enable; }", a).is_err());
        assert!(update("", &a.replace("org.example.App", "evil.*")).is_err());
        assert_eq!(
            update(&text, &serde_json::to_string(&Filters::default()).unwrap()).unwrap(),
            "// test\n"
        );
    }
}

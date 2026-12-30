use serde::{Deserialize, Serialize};

pub const ZOOMS: [u16; 7] = [150, 200, 300, 400, 600, 800, 1200];
pub const DOUBLE_TAP_MS: u64 = 350;

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum Shape {
    #[default]
    Circle,
    Square,
}

#[derive(Clone, Copy, Debug, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct MagnifierOptions {
    pub zoom: u16,
    pub size: u16,
    pub shape: Shape,
    pub crisp: bool,
}

impl Default for MagnifierOptions {
    fn default() -> Self {
        Self {
            zoom: 200,
            size: 280,
            shape: Shape::Circle,
            crisp: false,
        }
    }
}

impl MagnifierOptions {
    pub fn shader(&self, template: &str) -> String {
        template
            .replace("@SQUARE@", &(self.shape == Shape::Square).to_string())
            .replace("@CRISP@", &self.crisp.to_string())
            .replace("@HALF@", &(self.size / 2).to_string())
            .replace("@ZOOM@", &format!("{:.2}", f32::from(self.zoom) / 100.0))
    }

    pub fn zoom(&mut self, increase: bool) {
        if let Some(i) = ZOOMS.iter().position(|&z| z == self.zoom) {
            self.zoom = ZOOMS[if increase {
                (i + 1).min(ZOOMS.len() - 1)
            } else {
                i.saturating_sub(1)
            }];
        }
    }

    pub fn resize(&mut self, grow: bool) {
        self.size = if grow {
            (self.size + 20).min(900)
        } else {
            (self.size - 20).max(120)
        };
    }

    pub fn valid(&self) -> bool {
        ZOOMS.contains(&self.zoom)
            && (120..=900).contains(&self.size)
            && self.size.is_multiple_of(20)
    }
}

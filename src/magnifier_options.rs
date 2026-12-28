use serde::{Deserialize, Serialize};

pub const ZOOMS: [u16; 7] = [150, 200, 300, 400, 600, 800, 1200];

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
    pub fn valid(&self) -> bool {
        ZOOMS.contains(&self.zoom)
            && (120..=900).contains(&self.size)
            && self.size.is_multiple_of(20)
    }
}

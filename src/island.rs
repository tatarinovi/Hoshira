use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Card {
    Date,
    Weather,
    Record,
    Update,
    Assistant,
    Tasks,
    Track,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Island {
    order: [Card; 7],
    hidden: Vec<Card>,
    cycle_seconds: u8,
    compact_player: bool,
    pause_seconds: u8,
    meeting_minutes: u8,
    shelf_middle: bool,
}

impl Default for Island {
    fn default() -> Self {
        use Card::*;
        Self {
            order: [Date, Weather, Record, Update, Assistant, Tasks, Track],
            hidden: vec![],
            cycle_seconds: 5,
            compact_player: true,
            pause_seconds: 30,
            meeting_minutes: 10,
            shelf_middle: true,
        }
    }
}

impl Island {
    pub fn valid(&self) -> bool {
        fn unique(cards: &[Card]) -> bool {
            cards
                .iter()
                .enumerate()
                .all(|(i, card)| !cards[..i].contains(card))
        }
        unique(&self.order)
            && self.hidden.len() < self.order.len()
            && unique(&self.hidden)
            // OpenCode already has a switch. Permission requests remain visible.
            && !self.hidden.contains(&Card::Assistant)
            && (2..=30).contains(&self.cycle_seconds)
            && (5..=120).contains(&self.pause_seconds)
            && self.meeting_minutes <= 60
    }
}

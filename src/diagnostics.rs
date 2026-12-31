//! No journal output or command lines. Only query the shell's known units.
use crate::i18n as tr;
use serde_json::{Value, json};
use std::{collections::HashMap, process::Command};

const SERVICES: [(&str, &str); 3] = [
    ("hoshira-core.service", tr::SERVICE_CORE),
    ("hoshira-ui.service", tr::SERVICE_UI),
    ("yandex-music.service", tr::SERVICE_MUSIC),
];

pub fn report() -> Value {
    let out = Command::new("timeout")
        .args([
            "5",
            "systemctl",
            "--user",
            "show",
            "--no-pager",
            "--property=Id,LoadState,ActiveState,Result,UnitFileState",
        ])
        .args(SERVICES.map(|s| s.0))
        .output();
    parse(
        &out.ok()
            .map(|o| String::from_utf8_lossy(&o.stdout).into_owned())
            .unwrap_or_default(),
    )
}

fn parse(text: &str) -> Value {
    let rows: Vec<HashMap<_, _>> = text
        .split("\n\n")
        .map(|group| group.lines().filter_map(|l| l.split_once('=')).collect())
        .collect();
    let mut available = false;
    let services=SERVICES.map(|(unit,title)|{
        let row=rows.iter().find(|r|r.get("Id")==Some(&unit));
        let field=|key|row.and_then(|r|r.get(key).copied()).unwrap_or("");
        available|=row.is_some();
        let state=match (field("LoadState"),field("ActiveState")){
            ("not-found",_)=>"missing",
            (_,s @ ("active"|"inactive"|"failed"|"activating"|"deactivating"))=>s,
            _=>"unknown"
        };
        json!({"unit":unit,"title":title,"state":state,"result":field("Result"),"enabled":field("UnitFileState")})
    });
    json!({"v":1,"ok":true,"available":available,"services":services})
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn distinguishes_missing_and_disconnected() {
        let value = parse(
            "Id=yandex-music.service\nLoadState=not-found\nActiveState=inactive\n\nId=hoshira-core.service\nActiveState=failed\nResult=timeout\nSecret=not-public\n",
        );
        assert_eq!(value["services"][2]["state"], "missing");
        assert_eq!(value["services"][0]["result"], "timeout");
        assert_eq!(value["services"][1]["state"], "unknown");
        assert_eq!(parse("")["available"], false);
        assert!(!value.to_string().contains("not-public"));
    }
}

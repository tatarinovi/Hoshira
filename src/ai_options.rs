use crate::config::{Error, Result};
use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct Integration {
    pub enabled: bool,
    pub provider: String,
    pub base_url: String,
    pub model: String,
    pub use_key: bool,
    pub timeout: u16,
    pub context: u32,
    pub max_tokens: u32,
    pub temperature: f64,
    pub top_p: f64,
    pub stream: bool,
    pub thinking: String,
}

impl Default for Integration {
    fn default() -> Self {
        Self {
            enabled: false,
            provider: "openai".into(),
            base_url: "http://127.0.0.1:8080/v1".into(),
            model: String::new(),
            use_key: false,
            timeout: 120,
            context: 8192,
            max_tokens: 1024,
            temperature: 0.7,
            top_p: 0.95,
            stream: true,
            thinking: "auto".into(),
        }
    }
}

fn valid_url(url: &str) -> bool {
    let Some((scheme, rest)) = url.split_once("://") else {
        return false;
    };
    if !matches!(scheme, "http" | "https")
        || url.len() > 2048
        || !url.is_ascii()
        || url.contains(['?', '#', '@', '\\'])
        || url.bytes().any(|b| b <= 32 || b == 127)
    {
        return false;
    }
    let authority = rest.split('/').next().unwrap_or_default();
    let port = if let Some(ip) = authority.strip_prefix('[') {
        let Some((ip, suffix)) = ip.split_once(']') else {
            return false;
        };
        if ip.parse::<std::net::Ipv6Addr>().is_err() {
            return false;
        }
        suffix
    } else {
        let host = authority.split(':').next().unwrap_or_default();
        if host.split('.').any(|label| {
            label.is_empty()
                || label.starts_with('-')
                || label.ends_with('-')
                || !label
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b == b'-')
        }) {
            return false;
        }
        &authority[host.len()..]
    };
    port.is_empty()
        || port.strip_prefix(':').is_some_and(|s| {
            s.bytes().all(|b| b.is_ascii_digit()) && s.parse::<u16>().is_ok_and(|p| p > 0)
        })
}

impl Integration {
    pub fn validate(&self) -> Result<()> {
        if self.provider != "openai" || !valid_url(&self.base_url) {
            return Err(Error::new(
                "invalid_value",
                "Проверьте адрес API. Укажите HTTP или HTTPS без пароля и параметров",
            ));
        }
        if !matches!(
            self.thinking.as_str(),
            "auto" | "on" | "off" | "low" | "medium" | "high"
        ) || self.model.len() > 320
            || self.model.trim() != self.model
            || self.model.chars().any(char::is_control)
            || !(1..=900).contains(&self.timeout)
            || !(512..=1048576).contains(&self.context)
            || self.max_tokens == 0
            || self.max_tokens >= self.context
            || !(0.0..=2.0).contains(&self.temperature)
            || !(0.01..=1.0).contains(&self.top_p)
        {
            return Err(Error::new(
                "invalid_value",
                "Проверьте модель, таймаут и параметры генерации. Ответ должен быть короче контекста",
            ));
        }
        Ok(())
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct Conversation {
    pub enabled: bool,
    pub integration: String,
    pub name: String,
    pub user: String,
    pub prompt: String,
    pub count: u8,
    pub save: bool,
    pub reactions: bool,
    pub private: bool,
}

impl Default for Conversation {
    fn default() -> Self {
        Self {
            enabled: false,
            integration: "system".into(),
            name: "Наоми".into(),
            user: "Вы".into(),
            prompt: String::new(),
            count: 5,
            save: true,
            reactions: true,
            private: true,
        }
    }
}

impl Conversation {
    pub fn validate(&self) -> Result<()> {
        if !matches!(self.integration.as_str(), "system" | "none")
            || !(1..=10).contains(&self.count)
            || [&self.name, &self.user].iter().any(|name| {
                name.trim().is_empty() || name.len() > 128 || name.chars().any(char::is_control)
            })
            || self.prompt.len() > 16384
            || self.prompt.contains('\0')
        {
            return Err(Error::new(
                "invalid_value",
                "Проверьте настройки общения с Наоми",
            ));
        }
        Ok(())
    }
}

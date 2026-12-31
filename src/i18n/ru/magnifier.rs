//! Сообщения отдельной утилиты hoshira-magnifier.

pub(crate) const EXPECTED_FILE: &str = "Ожидается обычный файл лупы";
pub(crate) const MANUAL_CHANGE: &str = "Файл лупы изменён вручную";
pub(crate) const CONCURRENT_CHANGE: &str = "Файл лупы изменён во время перехода";
pub(crate) const UNAVAILABLE: &str = "Лупа Biri недоступна в Umbriel";
pub(crate) const CHECK_CONFIG: &str = "Проверьте путь NIRI_CONFIG";

pub(crate) fn missing_path(name: &str) -> String {
    format!("Нет абсолютного пути {name}")
}

pub(crate) fn rule_conflict(key: &str) -> String {
    format!("Конфликт лупы Biri с правилом {key}")
}

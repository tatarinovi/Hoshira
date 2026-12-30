//! Human output for desktop tools. Select public fields explicitly. In particular,
//! never copy command arguments, message text, window titles or previews into a terminal.
use serde_json::Value;
use std::{cmp::Reverse, fmt::Display};

fn list(value: &Value) -> &[Value] {
    value.as_array().map(Vec::as_slice).unwrap_or_default()
}

fn text(v: &Value) -> &str {
    v.as_str().filter(|s| !s.is_empty()).unwrap_or("—")
}

fn line(out: &mut String, label: impl Display, value: impl Display) {
    out.push_str(&format!("\n  {label:<23}  {value}"));
}

fn field(v: &Value) -> String {
    match v {
        Value::Bool(true) => "да".into(),
        Value::Bool(false) => "нет".into(),
        Value::Number(n) => n.to_string().trim_end_matches(".0").into(),
        _ => text(v).into(),
    }
}

fn fields(out: &mut String, v: &Value, labels: &[(&str, &str)]) {
    for &(key, label) in labels {
        if !v[key].is_null() && v[key] != "" {
            line(out, label, field(&v[key]));
        }
    }
}

fn desktop(d: &Value) -> String {
    if !d.is_object() {
        return "Нет данных рабочего стола · проверьте подключение к композитору".into();
    }
    let mut out = "Рабочий стол".to_owned();
    fields(
        &mut out,
        d,
        &[("keyboard", "Раскладка"), ("overview", "Открыт обзор")],
    );
    if d["casts_ready"] == false {
        line(&mut out, "Активных трансляций", "нет данных");
    } else {
        fields(&mut out, d, &[("active_casts", "Активных трансляций")]);
    }
    let spaces = list(&d["workspaces"]);
    let windows = list(&d["windows"]);
    out.push_str(&format!("\n\nРабочие столы · {}", spaces.len()));
    for w in spaces {
        let state = if w["focused"] == true {
            "в фокусе"
        } else if w["active"] == true {
            "активен"
        } else {
            ""
        };
        let label = format!("{} · №{}", text(&w["output"]), field(&w["index"]));
        let mut parts = vec![format!("ID {}", text(&w["id"]))];
        if let Some(name) = w["name"].as_str().filter(|s| !s.is_empty()) {
            parts.push(name.into());
        }
        if !state.is_empty() {
            parts.push(state.into());
        }
        line(&mut out, label, parts.join(" · "));
    }
    if windows.is_empty() {
        out.push_str("\n\nНет открытых окон");
    } else {
        out.push_str(&format!("\n\nОкна · {}", windows.len()));
        for w in windows {
            let focused = if w["focused"] == true {
                " · в фокусе"
            } else {
                ""
            };
            line(
                &mut out,
                format!("ID {}", text(&w["id"])),
                format!(
                    "{} · стол ID {}{focused}",
                    text(&w["app_id"]),
                    text(&w["workspace"])
                ),
            );
        }
    }
    out
}

fn history(h: &Value) -> String {
    let mut counts: Vec<_> = h["counts"].as_object().into_iter().flatten().collect();
    if counts.is_empty() {
        return "История запусков пуста".into();
    }
    let recent = list(&h["recent"]);
    counts.sort_by_key(|(app, n)| {
        (
            recent
                .iter()
                .position(|a| a == app.as_str())
                .unwrap_or(usize::MAX),
            Reverse(n.as_u64()),
        )
    });
    let mut out = format!("История запусков · приложений {}", counts.len());
    for (app, n) in counts {
        line(&mut out, app, format!("запусков {}", field(n)));
    }
    out
}

fn notifications(r: &Value) -> String {
    let messages = list(&r["notifications"]);
    if messages.is_empty() {
        return "Уведомлений нет".into();
    }
    let unread = r["unread_count"].as_u64().unwrap_or(0) as usize;
    let mut out = format!(
        "Уведомления · всего {} · непрочитанных {unread}",
        messages.len()
    );
    for (i, msg) in messages.iter().enumerate() {
        line(
            &mut out,
            text(&msg["app"]),
            if i < unread {
                "новое"
            } else {
                "прочитано"
            },
        );
    }
    out
}

fn gallery(r: &Value, thumbs: bool) -> String {
    let files = list(&r["files"]);
    let mut out = if thumbs {
        let count = files.iter().filter(|f| f.is_string()).count();
        format!("Миниатюры · готово {count} из {}", files.len())
    } else if files.is_empty() {
        "Изображений не найдено".into()
    } else {
        format!("Обои · {}", files.len())
    };
    for (i, file) in files.iter().enumerate() {
        out.push_str(&format!(
            "\n  {:>3}  {}",
            i + 1,
            file.as_str().unwrap_or("недоступно")
        ));
    }
    if r["truncated"] == true {
        out.push_str("\nДостигнут предел поиска · показана часть каталога");
    }
    out
}

fn capture(r: &Value) -> String {
    let mut out = match text(&r["event"]) {
        "requested" => {
            return format!(
                "Запрошен снимок {}",
                match text(&r["target"]) {
                    "screen" => "экрана",
                    "window" => "окна",
                    _ => "области",
                }
            );
        }
        "saved" => "Снимок сохранён",
        "compressed" => "Создана сжатая копия записи",
        "fits" => "Запись уже укладывается в лимит",
        _ => "Захват экрана",
    }
    .to_owned();
    line(&mut out, "Файл", text(&r["path"]));
    if let Some(bytes) = r["bytes"].as_u64() {
        line(
            &mut out,
            "Размер",
            format!("{:.2} МиБ", bytes as f64 / 1_048_576.),
        );
    }
    out
}

fn brightness(r: &Value) -> String {
    let devices = if r["level"].is_number() {
        std::slice::from_ref(r)
    } else {
        list(&r["devices"])
    };
    if devices.is_empty() {
        return "Нет доступных регуляторов яркости".into();
    }
    let mut out = "Яркость".to_owned();
    for device in devices {
        let name = device["output"]
            .as_str()
            .unwrap_or_else(|| text(&device["id"]));
        line(&mut out, name, format!("{} %", field(&device["level"])));
    }
    out
}

fn displays(r: &Value) -> String {
    let mut out = "Мониторы".to_owned();
    let Some(outputs) = r["outputs"].as_object().filter(|o| !o.is_empty()) else {
        return "Мониторы не обнаружены".into();
    };
    for (port, output) in outputs {
        let plan = &r["plan"][port];
        let model = text(&output["model"]);
        if plan.is_null() {
            line(&mut out, port, format!("{model} · выключен"));
            continue;
        }
        let mode = &plan["mode"];
        let hz = mode["refresh_rate"].as_u64().unwrap_or(0) as f64 / 1000.;
        line(
            &mut out,
            port,
            format!(
                "{model} · {}×{} · {hz} Гц",
                field(&mode["width"]),
                field(&mode["height"])
            ),
        );
        let mut info = format!(
            "позиция ({}, {}) · масштаб ×{}",
            field(&plan["x"]),
            field(&plan["y"]),
            field(&plan["scale"])
        );
        if plan["transform"] != "normal" {
            info.push_str(&format!(" · поворот {}", text(&plan["transform"])));
        }
        if output["vrr_supported"] == true {
            info.push_str(if plan["vrr"] == true {
                " · VRR вкл."
            } else {
                " · VRR выкл."
            });
        }
        line(&mut out, "", info);
    }
    out
}

fn profiles(r: &Value) -> String {
    let Some(profiles) = r["profiles"].as_object().filter(|p| !p.is_empty()) else {
        return "Нет сохранённых профилей мониторов".into();
    };
    let mut out = "Профили мониторов".to_owned();
    for (name, profile) in profiles {
        let outputs = profile["plan"]
            .as_object()
            .into_iter()
            .flat_map(|p| p.keys().map(String::as_str))
            .collect::<Vec<_>>();
        line(&mut out, name, outputs.join(" · "));
    }
    out
}

fn ngate(op: &str, r: &Value) -> String {
    let mut out = match op {
        "connect" => "NGate · запрос на подключение принят",
        "disconnect" => "NGate · запрос на отключение принят",
        "open" => "NGate · запрошено окно клиента",
        _ => "NGate",
    }
    .to_owned();
    let vpn = if r["busy"] == true {
        "ожидание клиента"
    } else if r["known"] != true || r["available"] != true {
        "неизвестно"
    } else if r["active"] == true {
        "подключён"
    } else {
        "отключён"
    };
    fields(
        &mut out,
        r,
        &[
            ("installed", "Клиент установлен"),
            ("running", "Клиент запущен"),
        ],
    );
    line(&mut out, "VPN", vpn);
    out
}

fn effects(r: &Value, operation: &str) -> String {
    let fork = r["biri"] == true;
    if operation == "detect" {
        return if fork {
            "Обнаружен Biri"
        } else {
            "Biri не обнаружен"
        }
        .into();
    }
    let mut out = match operation {
        "set" => "Настройки эффектов сохранены",
        _ if fork => "Эффекты Biri",
        _ => "Эффекты Niri",
    }
    .to_owned();
    fields(
        &mut out,
        r,
        &[
            ("revision", "Ревизия"),
            ("blur", "Размытие"),
            ("motion_enabled", "Анимации"),
            ("speed", "Замедление"),
        ],
    );
    if fork {
        line(
            &mut out,
            "Упругость окон",
            if r["elastic"].as_f64() == Some(1.) {
                "да"
            } else {
                "нет"
            },
        );
        fields(
            &mut out,
            r,
            &[
                ("stiffness", "Жёсткость"),
                ("damping", "Затухание"),
                ("coupling", "Связь"),
                ("pointer", "Отклик указателя"),
                ("pull", "Притяжение"),
                ("gain", "Усиление"),
                ("decay", "Спад"),
            ],
        );
        fields(
            &mut out,
            &r["filters"],
            &[
                ("display", "Фильтр экрана"),
                ("kelvin", "Температура, К"),
                ("window", "Фильтр окон"),
                ("app", "Приложение"),
            ],
        );
    }
    for motion in list(&r["motion_controls"]) {
        if motion["kind"] == "default" && motion["enabled"] == true {
            continue;
        }
        let value = match text(&motion["kind"]) {
            _ if motion["enabled"] == false => "выкл.".into(),
            "duration" => format!("{} мс", field(&motion["value"])),
            "spring" => format!("жёсткость {}", field(&motion["value"])),
            _ => "по умолчанию".into(),
        };
        let label = match text(&motion["name"]) {
            "workspace-switch" => "Смена рабочего стола",
            "window-open" => "Открытие окна",
            "window-close" => "Закрытие окна",
            "horizontal-view-movement" => "Прокрутка колонок",
            "window-movement" => "Перемещение окна",
            "window-resize" => "Изменение размера",
            "config-notification-open-close" => "Уведомление настройки",
            "screenshot-ui-open" => "Панель снимка",
            "overview-open-close" => "Обзор",
            "recent-windows-close" => "Недавние окна",
            "focus-ring" => "Контур фокуса",
            name => name,
        };
        line(&mut out, label, value);
    }
    out
}

const INPUT: &[(&str, &str)] = &[
    ("layouts", "Раскладки"),
    ("options", "Параметры XKB"),
    ("variants", "Варианты"),
    ("track", "Смена раскладки"),
    ("repeat_delay", "Задержка повтора, мс"),
    ("repeat_rate", "Повторов в секунду"),
    ("pointer_focus", "Фокус за мышью"),
    ("workspace_back", "Возврат на стол"),
    ("mouse_speed", "Скорость мыши"),
    ("mouse_accel", "Ускорение мыши"),
    ("mouse_natural", "Обратная прокрутка"),
    ("left_handed", "Для левшей"),
    ("pad_speed", "Скорость тачпада"),
    ("pad_accel", "Ускорение тачпада"),
    ("tap", "Касание для нажатия"),
    ("pad_natural", "Обратный скролл тачпада"),
    ("pad_lock", "Фиксация переноса"),
    ("pad_typing", "Пауза при наборе"),
    ("pad_external", "Пауза с мышью"),
    ("pad_scroll", "Прокрутка тачпада"),
    ("pad_click", "Нажатие тачпада"),
    ("pad_pinch", "Масштаб жестом"),
    ("corners_off", "Активные углы выкл."),
    ("scroll_delay", "Пауза прокрутки, мс"),
    ("workspace_delay", "Пауза смены стола, мс"),
];
const WINDOWS: &[(&str, &str)] = &[
    ("gaps", "Интервал, px"),
    ("focus", "Контур фокуса"),
    ("focus_width", "Толщина контура, px"),
    ("focus_color", "Активный контур"),
    ("focus_inactive", "Неактивный контур"),
    ("border", "Рамка"),
    ("border_width", "Толщина рамки, px"),
    ("border_color", "Активная рамка"),
    ("border_inactive", "Неактивная рамка"),
    ("shadow", "Тень"),
    ("softness", "Мягкость тени"),
    ("spread", "Размах тени"),
    ("centering", "Центрирование"),
    ("single_center", "Один столбец по центру"),
    ("initial_width", "Начальная ширина"),
    ("widths", "Ширина столбцов"),
];

// Never show the KDL source or arguments passed to an application.
fn action(s: &str) -> &str {
    s.split_whitespace()
        .next()
        .filter(|name| name.chars().all(|c| c.is_ascii_lowercase() || c == '-'))
        .unwrap_or("действие")
}

fn preset(section: &str, writing: bool, r: &Value) -> String {
    let title = match section {
        "input" => "Устройства ввода",
        "geometry" => "Расположение окон",
        "workspaces" => "Рабочие столы",
        "shortcuts" => "Горячие клавиши",
        "rules" => "Правила окон",
        "autostart" => "Автозапуск",
        _ => "Перенос правил окон",
    };
    let mut out = title.to_owned();
    if writing || section == "migrate-rules" {
        out.push_str(if r["changed"] == true {
            " · сохранено"
        } else {
            " · без изменений"
        });
    }
    fields(
        &mut out,
        r,
        &[
            ("file", "Файл"),
            ("revision", "Ревизия"),
            ("modifier", "Модификатор"),
        ],
    );
    let v = &r["value"];
    if section == "input" || section == "geometry" {
        fields(
            &mut out,
            v,
            if section == "input" { INPUT } else { WINDOWS },
        );
    } else if v.is_array() {
        if list(v).is_empty() {
            out.push_str("\n  Записей нет");
        }
        for (i, row) in list(v).iter().enumerate() {
            let index = i + 1;
            if row["readonly"] == true {
                line(&mut out, index, "только чтение");
                continue;
            }
            match section {
                "workspaces" => line(
                    &mut out,
                    text(&row["name"]),
                    row["output"]
                        .as_str()
                        .filter(|s| !s.is_empty())
                        .unwrap_or("любой экран"),
                ),
                "shortcuts" => line(&mut out, text(&row["key"]), action(text(&row["action"]))),
                "autostart" => {
                    let kind = if row["shell"] == true {
                        "сценарий"
                    } else {
                        "приложение"
                    };
                    line(
                        &mut out,
                        format!("{index} · {kind}"),
                        if row["enabled"] == true {
                            "вкл."
                        } else {
                            "выкл."
                        },
                    );
                }
                "rules" => {
                    line(
                        &mut out,
                        format!("Правило {index}"),
                        row["app"]
                            .as_str()
                            .filter(|s| !s.is_empty())
                            .unwrap_or("без фильтра ID"),
                    );
                    let count = list(&row["matches"]).len();
                    if count > 1 {
                        line(&mut out, "Условий", count);
                    }
                    let excluded = list(&row["excludes"]).len();
                    if excluded > 0 {
                        line(&mut out, "Исключений", excluded);
                    }
                    fields(
                        &mut out,
                        row,
                        &[
                            ("workspace", "Стол"),
                            ("output", "Монитор"),
                            ("fullscreen", "Полный экран"),
                            ("width", "Ширина"),
                            ("height", "Высота"),
                            ("x", "X"),
                            ("y", "Y"),
                            ("floating", "Плавающее"),
                            ("maximized", "Развёрнуто"),
                            ("opacity", "Непрозрачность"),
                            ("radius", "Радиус"),
                            ("clip", "Обрезка"),
                        ],
                    );
                }
                _ => (),
            }
        }
    }
    out
}

pub fn render(args: &[&str], r: &Value) -> Option<String> {
    Some(match args {
        ["desktop", "get"] => desktop(&r["desktop"]),
        ["magnifier", _] => {
            let opts = &r["magnifier"]["options"];
            if r["magnifier"]["active"] == true {
                format!("Лупа включена · {} % · {} px", opts["zoom"], opts["size"])
            } else {
                "Лупа выключена".into()
            }
        }
        ["desktop", "open"] => "Запрошено меню рабочего стола".into(),
        ["open-app", app, ..] if r["focused"] == true => format!("Переход к окну · {app}"),
        ["open-app", app, ..] => format!("Запуск приложения · {app}"),
        ["desktop", "widgets"] => "Запрошен редактор виджетов".into(),
        ["desktop", "clipboard"] => "Запрошена панель буфера обмена".into(),
        ["desktop", "capture" | "screenshot"] => "Запрошен выбор области снимка".into(),
        ["desktop", "record"] => "Команда записи экрана передана оболочке".into(),
        ["focus", "workspace", id] => format!("Фокус · рабочий стол ID {id}"),
        ["focus", "window", id] => format!("Фокус · окно ID {id}"),
        ["wallpaper", op, ..] => gallery(r, *op == "thumbnails"),
        ["shelf", "preview", ..] => match text(&r["kind"]) {
            "text" => format!(
                "Предпросмотр текста · символов {}",
                r["text"].as_str().unwrap_or_default().chars().count()
            ),
            "video" => "Подготовлен кадр видео".into(),
            _ => "Подготовлена миниатюра изображения".into(),
        },
        ["launcher", "history"] => history(&r["history"]),
        ["launcher", "forget", app] => format!("Приложение удалено из истории · {app}"),
        ["launcher", "clear"] => "История запусков очищена".into(),
        ["notifications", "list"] => notifications(r),
        ["notifications", "clear"] => "Уведомления очищены".into(),
        ["clipboard", "image", ..] => "Передача PNG в буфер обмена завершена".into(),
        ["capture", "compress" | "shot" | "shot-region", ..] => capture(r),
        ["displays", "list"] => displays(r),
        ["displays", "profiles", "save", name, ..] => {
            format!("Профиль мониторов сохранён · {name}")
        }
        ["displays", "profiles", "delete", name] => format!("Профиль мониторов удалён · {name}"),
        ["displays", "profiles"] => profiles(r),
        ["brightness", ..] => brightness(r),
        ["effects", op, ..] => effects(r, op),
        ["startup", _] => "Приложение запущено на выбранном рабочем столе".into(),
        ["preset", section, rest @ ..] => preset(section, !rest.is_empty(), r),
        ["ngate", op] => ngate(op, r),
        ["rawline", "key"] => "Ключ API Rawline сохранён".into(),
        ["login-sync", ..] if r["published"] == true => "Оформление экрана входа обновлено".into(),
        ["login-sync", ..] => "Синхронизация пропущена · нет каталога экрана входа".into(),
        _ => return None,
    })
}

//! Нативные ID и полные снимки Umbriel остаются внутри адаптера.
//! Публичная модель v1 использует десятичные строки, как и в Niri.
pub(crate) mod magnifier;
pub(crate) mod settings;
use crate::{
    compositor::umbriel_socket,
    config::{Error, Result},
    niri::Target,
};
use serde::de::DeserializeOwned;
use serde_json::{Value, json};
use std::{
    io::{BufRead, BufReader, Read, Write},
    os::unix::net::UnixStream,
    sync::{Mutex, mpsc},
    thread,
    time::Duration,
};

mod desktop;
use desktop::{Desktop, Event, Keyboard, Workspace};

const MAX_FRAME: u64 = 8 * 1024 * 1024;
const TIMEOUT: Duration = Duration::from_secs(1);
static CURRENT: Mutex<Option<Desktop>> = Mutex::new(None);

fn problem(message: impl ToString) -> Error {
    Error::new("umbriel", message)
}

fn stale() -> Error {
    Error::new("invalid_value", "Цель отсутствует или изменилась")
}

fn connect(request: Value) -> Result<BufReader<UnixStream>> {
    let mut socket = UnixStream::connect(umbriel_socket()?)?;
    socket.set_write_timeout(Some(TIMEOUT))?;
    socket.set_read_timeout(Some(TIMEOUT))?;
    writeln!(socket, "{request}")?;
    Ok(BufReader::new(socket))
}

fn read_frame<T: DeserializeOwned>(reader: &mut impl BufRead) -> Result<T> {
    let mut bytes = Vec::new();
    reader.take(MAX_FRAME).read_until(b'\n', &mut bytes)?;
    if bytes.last() != Some(&b'\n') {
        return Err(problem("Неполный или слишком большой ответ Umbriel"));
    }
    serde_json::from_slice(&bytes).map_err(problem)
}

pub(crate) fn request(command: Value) -> Result<Value> {
    let mut reply: Value = read_frame(&mut connect(command)?)?;
    if let Some(reason) = reply["err"].as_str() {
        return Err(problem(reason));
    }
    reply
        .get_mut("ok")
        .map(Value::take)
        .ok_or_else(|| problem("Нет подтверждения Umbriel"))
}

pub fn query(cmd: &str) -> Result<Value> {
    request(json!({"cmd":cmd}))
}

// The clipboard worker is a separate process. Never trust a cached window or
// the workspace's last selection while an overlay owns keyboard focus.
pub(crate) fn paste_app(id: &str, deadline: std::time::Instant) -> Option<String> {
    let mut reader = connect(json!({"cmd":"subscribe","events":[
        "windows","workspaces","overview","layers"
    ]}))
    .ok()?;
    let mut desktop = Desktop::default();
    let (mut overview, mut layers) = (false, false);
    for _ in 0..8 {
        let remaining = deadline.checked_duration_since(std::time::Instant::now())?;
        reader.get_ref().set_read_timeout(Some(remaining)).ok()?;
        let event: Event = read_frame(&mut reader).ok()?;
        overview |= matches!(event, Event::Overview { .. });
        layers |= matches!(event, Event::Layers { .. });
        desktop.apply(event);
        if overview && layers && desktop.ready() {
            return desktop.paste_app(id).map(str::to_owned);
        }
    }
    None
}

pub fn power(on: bool) -> Result<()> {
    let action = if on { "dpms-on" } else { "dpms-off" };
    request(json!({"cmd":"action","action":action})).map(drop)
}

#[derive(Default)]
struct Capabilities {
    // В проверенной main доступны actions и workspace-activate. Команда
    // workspace-activate не относится к действиям и отсутствует в списке.
    actions: bool,
    keyboard_can_set: bool,
}

impl Capabilities {
    fn from_actions(reply: &Value) -> Self {
        let Some(actions) = reply.as_array() else {
            return Self::default();
        };
        Self {
            actions: true,
            keyboard_can_set: actions.iter().any(|a| a["name"] == "keyboard-layout-set"),
        }
    }
}

fn workspace_request(
    target: &Workspace,
    fresh: &[Workspace],
    exact: bool,
) -> Result<Option<Value>> {
    let ws = fresh
        .iter()
        .find(|w| {
            w.id == target.id
                && w.output == target.output
                && w.index == target.index
                && w.attached()
        })
        .ok_or_else(stale)?;
    if ws.focused && ws.active {
        return Ok(None);
    }
    if exact {
        return Ok(Some(
            json!({"cmd":"workspace-activate","args":[ws.id,ws.output]}),
        ));
    }
    // В 1.1.0 позиция — число, а строка с цифрами была бы именем.
    if !matches!(ws.index, Some(1..=64)) {
        return Err(stale());
    }
    Ok(Some(
        json!({"cmd":"action","action":"workspace-switch","workspace":ws.index,"output":ws.output}),
    ))
}

pub fn focus(kind: Target, id: &str) -> Result<()> {
    let id = id.parse::<u64>().map_err(|_| stale())?;
    let command = match kind {
        Target::Window => {
            let state = CURRENT.lock().unwrap();
            let window = state
                .as_ref()
                .and_then(|s| s.window_target(id))
                .ok_or_else(stale)?;
            json!({"cmd":"action","action":"window-focus","window":window})
        }
        Target::Workspace => {
            let (target, exact) = {
                let state = CURRENT.lock().unwrap();
                let desktop = state.as_ref().ok_or_else(stale)?;
                (
                    desktop.workspace_target(id).ok_or_else(stale)?.clone(),
                    desktop.capabilities.actions,
                )
            };
            let fresh: Vec<Workspace> =
                serde_json::from_value(query("workspaces")?).map_err(problem)?;
            if CURRENT
                .lock()
                .unwrap()
                .as_ref()
                .and_then(|s| s.workspace_target(id))
                .is_none_or(|ws| ws.output != target.output || ws.index != target.index)
            {
                return Err(stale());
            }
            let Some(command) = workspace_request(&target, &fresh, exact)? else {
                return Ok(());
            };
            command
        }
    };
    request(command).map(drop)
}

fn layout_request(layout: &Keyboard, index: usize, can_set: bool) -> Result<Option<Value>> {
    let count = layout.names.len();
    if index >= count || layout.current_index >= count {
        return Err(Error::new("invalid_value", "Неизвестная раскладка"));
    }
    if index == layout.current_index {
        return Ok(None);
    }
    if can_set {
        Ok(Some(
            json!({"cmd":"action","action":"keyboard-layout-set","index":index+1}),
        ))
    } else if index == (layout.current_index + 1) % count {
        Ok(Some(
            json!({"cmd":"action","action":"keyboard-layout-next"}),
        ))
    } else {
        Err(Error::new(
            "unsupported",
            "Доступен только переход к следующей раскладке",
        ))
    }
}

pub fn switch_layout(index: u8) -> Result<()> {
    let layout: Keyboard = serde_json::from_value(query("keyboard-layouts")?).map_err(problem)?;
    let can_set = {
        let state = CURRENT.lock().unwrap();
        let desktop = state.as_ref().ok_or_else(stale)?;
        if desktop.keyboard.names != layout.names {
            return Err(stale());
        }
        desktop.capabilities.keyboard_can_set
    };
    if let Some(command) = layout_request(&layout, usize::from(index), can_set)? {
        request(command)?;
    }
    Ok(())
}

fn listen(wake: &mpsc::SyncSender<()>) -> Result<()> {
    // В 1.1.0 "actions" неизвестна. Не определяем возможности
    // пробными изменениями состояния композитора.
    let capabilities = Capabilities::from_actions(&query("actions").unwrap_or_default());
    let mut reader = connect(json!({"cmd":"subscribe","events":[
        "windows","workspaces","outputs","overview","keyboard_layout","layers"
    ]}))?;
    *CURRENT.lock().unwrap() = Some(Desktop::new(capabilities));
    let mut ready = false;
    loop {
        // Первый ответ на subscribe — уже событие. При отсутствии
        // физической клавиатуры keyboard_layout может не прийти вообще.
        let event: Event = read_frame(&mut reader)?;
        let complete = {
            let mut state = CURRENT.lock().unwrap();
            let desktop = state.as_mut().unwrap();
            desktop.apply(event) && desktop.ready()
        };
        if complete {
            if !ready {
                reader.get_ref().set_read_timeout(None)?;
                ready = true;
            }
            let _ = wake.try_send(());
        }
    }
}

pub fn subscribe(mut publish: impl FnMut(Value) + Send + 'static) -> Result<()> {
    // Медленный клиент Core не должен останавливать чтение Umbriel.
    // В очереди только сигнал. Публикуется последний снимок целиком.
    let (wake, changes) = mpsc::sync_channel(1);
    thread::Builder::new()
        .name("umbriel-desktop".into())
        .spawn(move || {
            while changes.recv().is_ok() {
                let snapshot = CURRENT
                    .lock()
                    .unwrap()
                    .as_ref()
                    .filter(|d| d.ready())
                    .map_or(Value::Null, Desktop::snapshot);
                publish(snapshot);
            }
        })?;
    thread::Builder::new()
        .name("umbriel-events".into())
        .spawn(move || {
            let mut delay = 250;
            loop {
                let _ = listen(&wake);
                if CURRENT.lock().unwrap().take().is_some_and(|d| d.ready()) {
                    delay = 250;
                    let _ = wake.try_send(());
                }
                thread::sleep(Duration::from_millis(delay));
                delay = (delay * 2).min(5000);
            }
        })?;
    Ok(())
}
#[cfg(test)]
mod tests;

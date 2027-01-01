mkdir -p "$XDG_CONFIG_HOME/niri/cfg"
printf 'include "cfg/input.kdl"\ninclude "cfg/autostart.kdl"\ninclude "cfg/keybinds.kdl"\ninclude "cfg/layout.kdl"\ninclude "cfg/animation.kdl"\n' >"$XDG_CONFIG_HOME/niri/config.kdl"
touch "$XDG_CONFIG_HOME/niri/cfg/"{input,autostart}.kdl
printf 'binds { Mod+T { spawn "kitty"; }; Mod+Shift+Q { close-window; }; }\n' >"$XDG_CONFIG_HOME/niri/cfg/keybinds.kdl"
printf 'layout { gaps 10; focus-ring { width 2; }; }\n' >"$XDG_CONFIG_HOME/niri/cfg/layout.kdl"
printf 'animations { slowdown 0.8; window-open { duration-ms 200; }; workspace-switch { spring damping-ratio=1.0 stiffness=900 epsilon=0.001; }; }\n' >"$XDG_CONFIG_HOME/niri/cfg/animation.kdl"
settings_call() { quickshell ipc --pid "$shell_pid" call settings "$@"; }
page_ready() { [[ $(settings_call current) == "$1" ]]; }
pages=(StylePage Zones Wallpapers Modules Displays Geometry Shortcuts Effects)
if "$bin" effects detect | jq -e '.biri' >/dev/null; then pages+=(Effects); fi
pages[9]=Alerts
pages+=(Applications InputDevices WindowRules Workspaces Autostart Account NetworkPage Home Integrations Diagnostics MotionPage LanguageModels PowerIdle Updates CalendarControls LaunchSettings ToolsSettings GameSettings AiUsageSettings OpenCodeSettings NaomiSettings IslandSettings ActivityPage AudioSettings)
pages[36]=NightLight
pages[37]=NaomiCommunication
pages[38]=PhonePage
for index in "${!pages[@]}"; do
    settings_call page "$index"
    until_ok page_ready "${pages[$index]}" || { tail -30 "$HOME/shell.log"; exit 1; }
    if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture "settings-$index"; fi
done
field_ready() { [[ $(settings_call field) == "$1" ]]; }
for label in "Моноширинный" "Starship" "Размер текста" "Фокус следует за указателем" "Срок хранения" "Сохранять историю на диске" "Режим тишины" "Проводная сеть" "Сила размытия" "Одежда" "Базовый образ" "Наушники" "Общение с ИИ" "Искусственный интеллект" "Смена карточек" "Оттенки серого" \
    "Параметры ответа" "Персонаж и диалог" "История диалогов" "Модель OpenCode" "Напоминание о встрече" "Системный трей" "История лаунчера" "Проверять AUR" "CryptoPro NGate"; do
    settings_call find "$label"
    until_ok field_ready "$label" || { echo "Не найдено поле $label"; tail -20 "$HOME/shell.log"; exit 1; }
    if [[ $label == "Проводная сеть" ]]; then
        before=$("$bin" config get | jq -c .config.layouts)
        move_module(){ quickshell ipc --pid "$shell_pid" call indicatorTest move "$@"; }
        move_module wired hidden 0
        hidden_wired(){ "$bin" config get | jq -e '.config.layouts["*"].top_right | (index("wired")==null and index("wifi")!=null)' >/dev/null; }
        until_ok hidden_wired
        capture icon-settings
        move_module wired top_right 0
        first_wired(){ "$bin" config get | jq -e '.config.layouts["*"].top_right[0]=="wired"' >/dev/null; }
        until_ok first_wired
        move_module notifications top_right 1
        split_saved(){ "$bin" config get | jq -e '.config.layouts["*"].top_right[0:2]==["wired","notifications"]' >/dev/null; }
        until_ok split_saved
        capture split-controls
        "$bin" config set layouts "$before" >/dev/null
    fi
done
settings_call close
until_ok page_ready ""
echo "Settings: ${#pages[@]} pages OK"

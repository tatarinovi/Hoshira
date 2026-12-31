#!/usr/bin/env bash
set -euo pipefail
python3 -IB tests/i18n.py
python3 -IB tests/service-strings.py
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo build --locked
if [[ ${1:-all} == fast ]]; then
    cargo test --locked --bin hoshira
else
    cargo test --locked
fi
lint=/usr/lib/qt6/bin/qmllint
if [[ ! -x $lint ]]; then lint=$(command -v qmllint); fi
args=()
IFS=: read -ra dirs <<< "${QML_IMPORT_PATH:-}"
for dir in "${dirs[@]}"; do args+=(-I "$dir"); done
"$lint" -W 0 "${args[@]}" -i ui/design/qmldir -i ui/services/audio/qmldir ui/*.qml ui/*/*.qml ui/*/*/*.qml
if command -v node >/dev/null; then
    node tests/i18n.cjs
    node tests/fox.cjs
    node tests/performance.cjs
    node tests/timed-lines.cjs
    node tests/audio-streams.cjs
    node tests/layout.cjs
    node tests/task-names.cjs
    node tests/shortcut-names.cjs
    node tests/umbriel-navigation.cjs
    node tests/banner-placement.cjs
else
    echo "Пропущены проверки анимации лисы и раскладки (нет Node.js)" >&2
fi

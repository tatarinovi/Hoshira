#!/usr/bin/env bash
# Run only on a desktop with PipeWire. No account, media files or network required.
set -euo pipefail
cd "$(dirname "$0")/.."
unit=integrations/yandex/yandex-music.service
: "${XDG_RUNTIME_DIR:?No user session}"
args=()
while IFS= read -r line; do
    case "$line" in
        ProtectHome=*|ProtectSystem=*|PrivateTmp=*|RestrictAddressFamilies=*|NoNewPrivileges=*|BindReadOnlyPaths=-%t/*)
            args+=(-p "${line//%t/$XDG_RUNTIME_DIR}") ;;
    esac
done < "$unit"
systemd-run --user --wait --collect --pipe "${args[@]}" \
    timeout 6 mpv --no-config --load-scripts=no --ao=pipewire --no-video \
    --mute=yes --length=0.25 av://lavfi:anullsrc

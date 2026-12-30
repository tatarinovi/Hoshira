#!/usr/bin/env bash
# No real updates, package manager, systemd, session bus or network.
set -euo pipefail
root=$(mktemp -d /tmp/hoshira-upgrade.XXXXXXXX)
cleanup() {
    if [[ -f $root/pid ]]; then kill "$(cat "$root/pid")" 2>/dev/null || true; fi
    rm -rf -- "$root"
}
trap cleanup EXIT
export HOME=$root XDG_RUNTIME_DIR=$root XDG_DATA_HOME=$root/data XDG_CONFIG_HOME=$root/config XDG_STATE_HOME=$root/state
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_ALLOW_PROTOCOL=file
unset WAYLAND_DISPLAY DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
mkdir -p "$root/.local/lib/hoshira" "$root/.local/bin" "$root/mock" "$root/repo/ui" "$root/repo/src"
bin="$root/.local/bin/hoshira"
cp "${CARGO_TARGET_DIR:-target}/debug/hoshira" "$bin"
release=$root/.local/lib/hoshira/releases/installed
mkdir -p "$release"
ln -s "$root/repo" "$release/source"
ln -s "$release" "$root/.local/lib/hoshira/current"
cd "$root/repo"
git init -qb main
git config user.name Tester
git config user.email ci@localhost
echo /target/ >.gitignore
touch Cargo.lock src/main.rs ui/shell.qml
git add .
git commit -qm base
base=$(git rev-parse HEAD)
echo update >ui/shell.qml
git commit -qam next
git branch upstream
git switch -qc test "$base"
git branch -f main "$base"
git switch -q main
git remote add origin https://github.com/tatarinovi/Hoshira.git
REAL_GIT=$(command -v git)
export REAL_GIT
cat >"$root/mock/git" <<'SH'
#!/usr/bin/env bash
if [[ $1 == fetch ]]; then exec "$REAL_GIT" update-ref refs/remotes/origin/main refs/heads/upstream; fi
exec "$REAL_GIT" "$@"
SH
cat >"$release/install-session" <<'SH'
#!/usr/bin/env bash
set -eu
case "$1" in
    --stage)
        [[ $(git -C "$HOME/repo" show "$3:ui/shell.qml") == update && ! -e "$HOME/fail-build" ]]
        mkdir -p "$HOME/.local/lib/hoshira/releases/test"
        echo "$3" >"$HOME/.local/lib/hoshira/releases/test/revision"
        echo "$HOME/.local/lib/hoshira/releases/test";;
    --apply)
        [[ "$HOSHIRA_EXPECTED_RELEASE" == "$HOME/.local/lib/hoshira/releases/installed" ]]
        [[ $(cat "$2/revision") == "$(git -C "$HOME/repo" rev-parse HEAD)" ]]
        touch "$HOME/reloaded";;
    *) exit 2;;
esac
SH
chmod +x "$release/install-session"
for tool in pkexec pacman sudo paru yay; do
    printf '#!/bin/sh\necho "%s $*" >>"$HOME/packages"\necho "(2/8) upgrading linux [##] 100%%"\necho "private-build-log"\nexit "${FAKE_EXIT:-0}"\n' "$tool" >"$root/mock/$tool"
done
chmod +x "$root"/mock/*
export PATH=$root/mock:$PATH
upgrade(){ script -qec "$bin --json upgrade $1" /dev/null </dev/null; }
if "$bin" upgrade system </dev/null >"$root/blocked"; then exit 1; fi
test ! -f "$root/packages"
upgrade system
upgrade all
printf 'sudo pacman -Syu\nparu -Syu\n' | cmp - "$root/packages"
if "$bin" upgrade all --gui </dev/null >"$root/out"; then exit 1; fi
grep '"consent"' "$root/out"
"$bin" upgrade system --gui </dev/null >"$root/receipt" 2>"$root/progress"
grep -q '"phase":"install"' "$root/progress"
grep -q '"current":2' "$root/progress"
grep -q '"ok":true' "$root/receipt"
if grep -q 'private-build-log' "$root/receipt" "$root/progress"; then exit 1; fi
"$bin" upgrade all --gui --allow-aur-builds </dev/null
cmp - "$root/packages" <<'LOG'
sudo pacman -Syu
paru -Syu
pkexec --disable-internal-agent /usr/bin/pacman -Syu --noconfirm
paru -Syu --nocombinedupgrade --batchinstall --nosudoloop --sudo /usr/bin/pkexec --sudoflags=--disable-internal-agent --pacman /usr/bin/pacman --noconfirm
LOG
if FAKE_EXIT=126 "$bin" upgrade system --gui >"$root/out"; then exit 1; fi
grep '"cancelled"' "$root/out"
if FAKE_EXIT=127 "$bin" upgrade system --gui >"$root/out"; then exit 1; fi
grep '"authorization"' "$root/out"
if FAKE_EXIT=1 "$bin" upgrade all --gui --allow-aur-builds >"$root/out"; then exit 1; fi
grep '"packages"' "$root/out"
! grep '^yay' "$root/packages"
touch local
if upgrade hoshira >"$root/out"; then exit 1; fi
grep '"dirty"' "$root/out"
rm local
git remote set-url origin https://github.com/tatarinovi/OtherProject.git
if upgrade hoshira >"$root/out"; then exit 1; fi
grep '"remote"' "$root/out"
git remote set-url origin git@github.com:tatarinovi/Hoshira.git
touch "$root/fail-build"
if upgrade hoshira >"$root/out"; then exit 1; fi
grep '"build"' "$root/out"
test "$(git rev-parse HEAD)" = "$base"
rm "$root/fail-build"
git remote set-url origin https://github.com/tatarinovi/Hoshira.git
 "$bin" upgrade hoshira --gui </dev/null | jq -e '.ok and .changed'
test -e "$root/reloaded"
test "$(git rev-parse HEAD)" = "$(git rev-parse upstream)"
echo UPGRADE_PASS

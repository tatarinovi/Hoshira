#!/usr/bin/env bash
# No live package databases, Git repository, timers or remote requests.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-updates.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
bin=$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")
export HOME=$tmp XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_CONFIG_HOME=$tmp/config
mkdir -p "$tmp"/{bin,project/{.git,src,ui},.local/lib/hoshira}
touch "$tmp/project/Cargo.lock" "$tmp/project/src/main.rs" "$tmp/log"
ln -s "$tmp/project/ui" "$tmp/.local/lib/hoshira/ui"
export OLD_SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa NEW_SHA=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
cat >"$tmp/bin/git" <<'SH'
#!/bin/bash
set -eu
[[ $PWD == "$HOME/project" && $GIT_NO_LAZY_FETCH == 1 ]]
case "$*" in
    'rev-parse --verify HEAD') echo "$OLD_SHA" ;;
    'rev-parse --is-shallow-repository') echo false ;;
    "merge-base --is-ancestor $NEW_SHA $OLD_SHA") [[ ${STATE:-} == ahead ]] ;;
    "merge-base --is-ancestor $OLD_SHA $NEW_SHA") exit 1 ;;
    "merge-base $NEW_SHA $OLD_SHA") [[ ${STATE:-} == diverged ]] ;;
    *) echo bad >>"$HOME/log"; exit 1 ;;
esac
SH
cat >"$tmp/bin/checkupdates" <<'SH'
#!/bin/bash
set -eu
[[ $CHECKUPDATES_DB == "$XDG_CACHE_HOME/hoshira/updates/pacman" && $* == --nocolor ]]
echo pacman >>"$HOME/log"
case ${PAC:-} in
    error) exit 1 ;;
    missing) exit 127 ;;
    current) exit 2 ;;
    bad) echo "unexpected" ;;
    *) printf 'package-one 1:1-2 -> 1:2-2\npackage-two 1 -> 2\n' ;;
esac
SH
cat >"$tmp/bin/pacman" <<'SH'
#!/bin/bash
set -eu
[[ $* == "-Qm --color never" ]]
echo foreign >>"$HOME/log"
printf 'pkg++ 1-1\nprivate-local 1\nolder 1:2-4\n'
SH
cat >"$tmp/bin/vercmp" <<'SH'
#!/bin/bash
set -eu
case "$*" in
    '1-1 2-1') echo -1 ;;
    '1:2-4 9-4') echo 1 ;;
    *) exit 1 ;;
esac
SH
cat >"$tmp/bin/curl" <<'SH'
#!/bin/bash
set -eu
[[ $1 == -q && $* != *"$OLD_SHA"* && $* != *private-local* ]]
case "${!#}" in
    "https://api.github.com/repos/tatarinovi/Hoshira/commits?sha=main&per_page=40")
        echo github >>"$HOME/log"
        case ${STATE:-} in
            current) echo "[{\"sha\":\"$OLD_SHA\"}]" ;;
            ahead|different|diverged) echo "[{\"sha\":\"$NEW_SHA\"}]" ;;
            error) exit 6 ;;
            limit) printf '{}\n429'; exit 0 ;;
            *) echo "[{\"sha\":\"$NEW_SHA\"},{\"sha\":\"$OLD_SHA\"}]" ;;
        esac ;;
    'https://aur.archlinux.org/rpc/v5/info')
        [[ $* == *"--get --data-binary @-"* ]]
        [[ $(cat) == 'arg%5B%5D=pkg%2B%2B&arg%5B%5D=private-local&arg%5B%5D=older' ]]
        echo aur >>"$HOME/log"
        echo '{"type":"multiinfo","results":[{"Name":"pkg++","Version":"2-1"},{"Name":"older","Version":"9-4"}]}' ;;
    *) echo bad >>"$HOME/log"; exit 1 ;;
esac
printf '200'
SH
chmod +x "$tmp"/bin/*
export PATH="$tmp/bin:/usr/bin"
updates(){ "$bin" updates "$@"; }
check(){ jq -e "$1" >/dev/null; }
updates status | check '.sources.aur.state=="unknown" and .sources.hoshira.checked_at==null'
updates due 0 all | check '.sources.pacman.stale'
[[ ! -s $tmp/log && ! -d $tmp/cache ]]
updates check | check '.new_updates==["hoshira","pacman"] and .ok and .sources.hoshira.state=="available" and .sources.pacman.items[1].latest=="2" and .sources.aur.state=="unknown"'
cache=$tmp/cache/hoshira/updates/v1.json
[[ $(stat -c %a "$cache") == 600 && $(cat "$tmp/log") == $'github\npacman' ]]
updates due 6 >/dev/null
updates status 24 >/dev/null
[[ $(wc -l < "$tmp/log") == 2 ]]
updates due 12 all | check '.new_updates==["aur"] and .sources.aur.items == [{"name":"pkg++","current":"1-1","latest":"2-1"}]'
[[ $(cat "$tmp/log") == $'github\npacman\nforeign\naur' ]]
updates due 24 all >/dev/null
[[ $(wc -l < "$tmp/log") == 4 ]]
jq '.pacman.attempted_at -= 26000 | .pacman.checked_at -= 26000' "$cache" >"$tmp/past"
cat "$tmp/past" >"$cache"
updates status 6 | check '.sources.pacman.stale'
updates due 12 | check '.sources.pacman.stale|not'
[[ $(wc -l < "$tmp/log") == 4 ]]
PAC=error updates due 6 | check '.sources.pacman.stale and .sources.pacman.error.code=="pacman" and .sources.pacman.items[1].name=="package-two" and .sources.aur.state=="available"'
updates due 6 >/dev/null
[[ $(wc -l < "$tmp/log") == 5 ]]
updates check all | check '.new_updates==[]'
updates status | check '.new_updates==[]'
jq '.pacman.items[0].latest="older" | .pacman.items |= reverse' "$cache" >"$tmp/past"
cat "$tmp/past" >"$cache"
updates check all | check '.new_updates==["pacman"]'
PAC=current STATE=limit updates check | check '.sources.pacman.state=="current" and .sources.hoshira.error.code=="rate_limited" and .sources.hoshira.latest==env.NEW_SHA'
PAC=missing updates check pacman | check '.sources.pacman.error.code=="unavailable"'
PAC=bad updates check pacman | check '.sources.pacman.error.code=="invalid_response"'
for state in current ahead different diverged; do
    STATE=$state updates check hoshira | check ".sources.hoshira.state == \"${state/ahead/local_ahead}\""
done
if updates due 1 all >"$tmp/failure"; then exit 1; fi
check '.error.code=="usage"' <"$tmp/failure"
if grep -q bad "$tmp/log"; then exit 1; fi
# A local build can identify its checkout without an install. A copied
# standalone executable must not fall back to the build machine's path.
unlink "$tmp/.local/lib/hoshira/ui"
mkdir -p "$tmp/project/target/debug"
cp "$bin" "$tmp/project/target/debug/hoshira"
STATE=current "$tmp/project/target/debug/hoshira" updates check hoshira | check '.sources.hoshira.state=="current"'
cp "$bin" "$tmp/bin/hoshira"
"$tmp/bin/hoshira" updates check hoshira | check '.sources.hoshira.error.code=="not_installed"'
echo UPDATES_PASS

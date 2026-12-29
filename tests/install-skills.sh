#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
export HOME
HOME=$(mktemp -d)
trap 'rm -rf -- "$HOME"' EXIT
cd "$HOME"
dest="$HOME/.agents/skills"
"$root/tools/install-skills"
for name in hoshira-settings biri-settings hoshira-apps; do
    diff -r "$root/integrations/skills/$name" "$dest/$name"
    grep -Fxq "name: $name" "$dest/$name/SKILL.md"
done
printf 'local edit\n' > "$dest/hoshira-settings/SKILL.md"
mv "$dest/biri-settings" "$HOME/original"
ln -s "$HOME/missing" "$dest/biri-settings"
"$root/tools/install-skills"
grep -Fxq 'local edit' "$dest/hoshira-settings/SKILL.md"
test -L "$dest/biri-settings"
test ! -e "$HOME/missing"

#!/usr/bin/env bash
# Exercise the clean-up contract without touching an actual installation.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /tmp/hoshira-psd-test.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
dir=$tmp/target/naomi-see-through
art=$tmp/target/naomi-psd-results
cli=$tmp/tools/naomi-psd/see-through
mkdir -p "$(dirname "$cli")" "$art" "$dir"
cp tools/naomi-psd/see-through "$cli"
touch "$art/keep.psd" "$dir/keep"
refuse() {
    if "$cli" remove --yes >/dev/null 2>&1; then
        echo 'Не сработала защита удаления' >&2
        exit 1
    fi
}
refuse
test -f "$dir/keep"
echo 'hoshira-see-through:1' > "$dir/.hoshira-isolated"
"$cli" remove >/dev/null
test -f "$dir/keep"
touch "$dir/.installing"
refuse
echo "$$" > "$dir/.installing"
refuse
mv "$dir/.installing" "$dir/.ready"
(
    exec 8<"$dir"
    flock -x 8
    refuse
)
mv "$dir" "$tmp/moved"
ln -s "$tmp/moved" "$dir"
refuse
test -f "$tmp/moved/keep"
unlink "$dir"
mv "$tmp/moved" "$dir"
ln -s "$art" "$dir/link"
echo 99999999 > "$dir/.installing"
"$cli" remove --yes >/dev/null
test ! -e "$dir"
test -f "$art/keep.psd"
echo 'OK — тестовая установка удалена, результаты сохранены'

palette() { quickshell ipc --pid "$1" call Virtual-0-top_1 colors; }
auto_colors() { [[ $(palette "$1") =~ ^#[0-9a-f]{6}\|#[0-9a-f]{6}$ && $(palette "$1") != '#a8e6d2|#242d3b' ]]; }
"$bin" config set preferences '{"auto_accent":true,"auto_tint":true}' | jq -e .changed
until_ok auto_colors "$first"
until_ok auto_colors "$second"
[[ $(palette "$first") == "$(palette "$second")" ]]
"$bin" config set preferences '{"auto_accent":false,"auto_tint":false}' | jq -e .changed
manual_colors() { [[ $(palette "$1") == '#a8e6d2|#242d3b' ]]; }
until_ok manual_colors "$first"
until_ok manual_colors "$second"
echo 'Palette: automatic and manual on two clients OK'

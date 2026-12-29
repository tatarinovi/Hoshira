desktop_call(){ quickshell ipc --pid "$shell_pid" call desktop "$@"; }
desktop_ready(){ [[ $(desktop_call current) == "$1" ]]; }
for page in open clipboard widgets;do
    desktop_call "$page"
    expected=$page
    if [[ $page == open ]]; then expected=tools;fi
    until_ok desktop_ready "$expected"
    if [[ $page == widgets ]]; then
        desktop_call populate
        desktop_call revert
        desktop_call repeatEdit
    fi
    if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture "desktop-$page";fi
done
desktop_call commit
until_ok desktop_ready ""
saved_widgets(){ "$bin" config get | jq -e '.config.preferences.widgets.winit|length==3 and .[0].x==500' >/dev/null; }
until_ok saved_widgets
desktop_call widgets
desktop_call populate
desktop_call abandon
until_ok desktop_ready ""
saved_widgets
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture desktop-saved;fi
context_ready(){ [[ $(quickshell ipc --pid "$shell_pid" call context-winit ready) == true ]]; }
context_call(){
    # WidgetWindow remaps when edit mode ends. Wait for Qt to own a surface.
    until_ok context_ready
    quickshell ipc --pid "$shell_pid" call context-winit "$@"
}
menu_ready(){ [[ $(desktop_call menuKind) == "$1" ]]; }
mkdir -p "$HOME/photos/Горы #1"
cp ui/assets/dusk.png "$HOME/photos/Горы #1/1.png"
"$bin" config set preferences "$(jq -cn --arg path "$HOME/photos" '{gallery_folder:$path}')" |jq -e .ok
context_call blank
until_ok menu_ready tools
desktop_call openGallery
until_ok desktop_ready wallpapers
can_choose(){ [[ $(desktop_call canChoose) == true ]]; }
until_ok can_choose
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture wallpaper-strip; fi
desktop_call pick
until_ok desktop_ready ""
"$bin" config get | jq -e --arg path "$HOME/photos/Горы #1/1.png" '.config.wallpapers=={"*":$path}'
"$bin" config set wallpapers '{}' |jq -e .ok
"$bin" config set preferences '{"gallery_folder":""}' |jq -e .ok
echo 'Desktop: wallpaper strip from context menu OK'
context_call card
until_ok menu_ready widget
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture widget-menu;fi
desktop_call editCard
until_ok desktop_ready widgets
[[ $(desktop_call selectedCard) == 0 ]]
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture widget-clock;fi
desktop_call abandon
context_call card
until_ok menu_ready widget
desktop_call removeCard
removed_clock(){ "$bin" config get | jq -e '.config.preferences.widgets.winit | length==2 and all(.kind!="clock")' >/dev/null; }
until_ok removed_clock
"$bin" config set preferences '{"widgets":{"winit":[{"kind":"note","width":260,"height":158,"x":500,"y":160,"opacity":70,"text":"Проверка"}]}}' |jq -e .ok
sleep .2
context_call card
until_ok menu_ready widget
desktop_call removeCard
menu_ready widget
"$bin" config get | jq -e '.config.preferences.widgets.winit[0].kind=="note"'
desktop_call removeCard
note_removed(){ "$bin" config get | jq -e '.config.preferences.widgets=={}' >/dev/null; }
until_ok note_removed
"$bin" config set preferences '{"widgets":{}}' |jq -e .ok
echo 'Desktop: tools, clipboard, widget commit, undo, redo, cancel OK'

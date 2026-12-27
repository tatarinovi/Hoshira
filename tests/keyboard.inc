keyboard_visible() { niri msg layers | grep -q 'Namespace: "sorae-keyboard"'; }
keyboard_hidden() { ! keyboard_visible; }
until_ok keyboard_visible
if [[ -n ${SORAE_TEST_SHOTS:-} ]]; then
    sleep .16
    niri msg action screenshot-screen --show-pointer false --path "$HOME/keyboard.png"
    until_ok test -s "$HOME/keyboard.png"
    cp "$HOME/keyboard.png" "$SORAE_TEST_SHOTS/"
fi
until_ok keyboard_hidden
echo 'Keyboard: transient overlay OK'

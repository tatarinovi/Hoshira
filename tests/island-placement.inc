# Sourced by tests/ui.sh in the isolated Biri session.
(
    [[ "$HOME" == /tmp/hoshira-ui.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
    centered() { [[ $(launcher_call "panel-winit-$1" islandCentered) == true ]]; }
    for edge in bottom top; do
        other=top
        if [[ $edge == top ]]; then other=bottom; fi
        layout=$(jq -cn --arg panel "${other}_right" --arg zone "${edge}_center" \
            '{"*":{($panel):["tray","keyboard","control","notifications"],($zone):["island"]}}')
        "$bin" config set layouts "$layout" | jq -e .changed
        until_ok centered "$edge"
    done
    "$bin" config set layouts "$defaults" | jq -e .changed
    until_ok modules_on top "workspaces,island,tray,control"
    if grep -E 'EdgePanel[.]qml.*Binding loop detected' "$HOME/buttons.log"; then exit 1; fi
    echo "Island: centered after moving across panel edges, no binding loops"
)

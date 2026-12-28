.pragma library

function canonical(chord, modifier) {
    const parts = chord.trim().toLowerCase().split("+");
    const trigger = parts.pop();
    const aliases = {mod:modifier.toLowerCase(),control:"ctrl",win:"super",iso_level3_shift:"mod5"};
    return parts.map(part => aliases[part] ?? part).sort().concat(trigger).join("+");
}

function keyName(key) {
    if ((key >= Qt.Key_A && key <= Qt.Key_Z) || (key >= Qt.Key_0 && key <= Qt.Key_9))
        return String.fromCharCode(key);
    if (key >= Qt.Key_F1 && key <= Qt.Key_F35)
        return "F" + (key - Qt.Key_F1 + 1);
    switch (key) {
        case Qt.Key_Return: return "Return";
        case Qt.Key_Enter: return "KP_Enter";
        case Qt.Key_Tab: case Qt.Key_Backtab: return "Tab";
        case Qt.Key_Backspace: return "BackSpace";
        case Qt.Key_Space: return "Space";
        case Qt.Key_Left: return "Left";
        case Qt.Key_Right: return "Right";
        case Qt.Key_Up: return "Up";
        case Qt.Key_Down: return "Down";
        case Qt.Key_Insert: return "Insert";
        case Qt.Key_Delete: return "Delete";
        case Qt.Key_Home: return "Home";
        case Qt.Key_End: return "End";
        case Qt.Key_PageUp: return "Page_Up";
        case Qt.Key_PageDown: return "Page_Down";
        case Qt.Key_Escape: return "Escape";
        case Qt.Key_Print: return "Print";
        case Qt.Key_Equal: case Qt.Key_Plus: return "equal";
        case Qt.Key_Minus: case Qt.Key_Underscore: return "minus";
        case Qt.Key_Semicolon: return "semicolon";
        case Qt.Key_Apostrophe: return "apostrophe";
        case Qt.Key_QuoteLeft: return "grave";
        case Qt.Key_BracketLeft: return "bracketleft";
        case Qt.Key_BracketRight: return "bracketright";
        case Qt.Key_Comma: return "comma";
        case Qt.Key_Period: return "period";
        case Qt.Key_Slash: return "slash";
        case Qt.Key_Backslash: return "backslash";
        case Qt.Key_MicMute: return "XF86AudioMicMute";
        case Qt.Key_MonBrightnessUp: return "XF86MonBrightnessUp";
        case Qt.Key_MonBrightnessDown: return "XF86MonBrightnessDown";
        case Qt.Key_VolumeUp: return "XF86AudioRaiseVolume";
        case Qt.Key_VolumeDown: return "XF86AudioLowerVolume";
        case Qt.Key_VolumeMute: return "XF86AudioMute";
        case Qt.Key_MediaPlay: return "XF86AudioPlay";
        case Qt.Key_MediaNext: return "XF86AudioNext";
        case Qt.Key_MediaPrevious: return "XF86AudioPrev";
        default: return "";
    }
}

function chord(key, modifiers, mod) {
    const name = keyName(key);
    if (!name) return "";
    const keys = [];
    for (const [mask, label] of [[Qt.MetaModifier,"Super"],[Qt.ControlModifier,"Ctrl"],[Qt.AltModifier,"Alt"],[Qt.ShiftModifier,"Shift"]])
        if (modifiers & mask)
            keys.push(mod.toLowerCase() === label.toLowerCase() ? "Mod" : label);
    return keys.concat(name).join("+");
}

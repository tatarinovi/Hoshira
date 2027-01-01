.pragma library

// All points are on the same 24-unit canvas. Keep line tips inside the outer 2-unit gutter.
const ring = "M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12 Z";
const screen = "M5 4 H19 Q21 4 21 6 V15 Q21 17 19 17 H5 Q3 17 3 15 V6 Q3 4 5 4 Z";
const frame = "M6 4 H18 Q21 4 21 7 V17 Q21 20 18 20 H6 Q3 20 3 17 V7 Q3 4 6 4 Z";
const battery = "M5 6 H16 Q19 6 19 9 V15 Q19 18 16 18 H5 Q2 18 2 15 V9 Q2 6 5 6 Z M22 10 V14";
const speaker = "M3 9 H6 L11 5 V19 L6 15 H3 Z";
const slash = " M3 3 L21 21";
const paths = {
    eye: "M2 12 Q12 -2 22 12 Q12 26 2 12 Z M9 12 A3 3 0 1 1 15 12 A3 3 0 1 1 9 12",
    eyeOff: "M6 8 Q4 9 2 12 Q8 21 16 18 M10 5.5 Q17 4 22 12 L20 15 M9 10 A3 3 0 0 0 14 15" + slash,
    ai_usage: "M10 4 C11.5 10 12 11 18 12 C12 13 11 14 10 21 C9 14 8 13 2 12 C8 11 9 10 10 4 Z M19 2 V8 M16 5 H22",
    openrouter: "M2 12 H6 C11 12 11 6 17 6 H21 M17 2 L21 6 L17 10 M6 12 C11 12 11 18 17 18 H21 M17 14 L21 18 L17 22",
    shot_select: "M4 3 L20 12 L13 14 L10 21 Z",
    shot_screen: "M3 9 V5 Q3 3 5 3 H9 M15 3 H19 Q21 3 21 5 V9 M21 15 V19 Q21 21 19 21 H15 M9 21 H5 Q3 21 3 19 V15",
    shot_dropper: "M13 7 L17 3 Q19 1 21 3 Q23 5 21 7 L17 11 M11 5 L19 13 M12 8 L4 16 L3 21 L8 20 L16 12",
    shot_arrow: "M4 20 L19 5 M7 5 H19 V17",
    shot_rect: frame,
    shot_pen: "M4 15 L16 3 Q17 2 18 3 L21 6 Q22 7 21 8 L9 20 L3 21 Z M14 5 L19 10",
    shot_number: ring + " M9 10 L12 8 V16 M10 16 H14",
    shot_text: "M5 7 V4 H19 V7 M12 4 V20 M9 20 H15",
    shot_blur: "M4 4 H10 V10 H4 Z M14 4 H20 V10 H14 Z M4 14 H10 V20 H4 Z M14 14 H20 V20 H14 Z",
    shot_undo: "M9 4 L3 10 L9 16 M3 10 H14 Q21 10 21 18",
    shot_ocr: "M3 8 V4 H8 M16 4 H21 V8 M3 16 V20 H8 M16 20 H21 V16 M7 10 H17 M7 14 H14",
    shot_save: "M12 3 V15 M7 10 L12 15 L17 10 M4 15 V20 H20 V15",
    shot_copy: "M11 9 H19 Q21 9 21 11 V19 Q21 21 19 21 H11 Q9 21 9 19 V11 Q9 9 11 9 Z M15 5 Q15 3 13 3 H5 Q3 3 3 5 V13 Q3 15 5 15",

    game: "M8 6 H16 Q19 6 20 10 L21.5 16 Q22 19 19.5 19 Q18 19 15 15.5 H9 Q6 19 4.5 19 Q2 19 2.5 16 L4 10 Q5 6 8 6 Z M6.5 11 H10 M8.25 9.25 V12.75 M14.5 12 h0.2 M17 10 h0.2",
    home: "M3 10 L12 2.8 L21 10 V19 Q21 21 19 21 H15 V14 H9 V21 H5 Q3 21 3 19 Z",
    shield: "M12 2 L21 6 V11 C21 16 17 20 12 22 C7 20 3 16 3 11 V6 Z M8 12 L11 15 L16 9",
    account: "M16 7.5 A4 4 0 1 1 8 7.5 A4 4 0 1 1 16 7.5 M4 21 C4 12 20 12 20 21",
    thermometer: "M9 14 V5 A3 3 0 0 1 15 5 V14 A5 5 0 1 1 9 14 M12 9 V18 M11 18 H13",
    performance: "M2.5 12 H7 L10 4 L14 20 L17 12 H21.5",
    record: "M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 M17 12 A5 5 0 1 1 7 12 A5 5 0 1 1 17 12",
    clipboard: "M9 5 H6 Q4 5 4 7 V20 Q4 22 6 22 H18 Q20 22 20 20 V7 Q20 5 18 5 H15 M9 3 H15 V7 H9 Z M8 12 H16 M8 16 H13",
    capture: "M3 9 V4 H8 M16 4 H21 V9 M21 15 V20 H16 M8 20 H3 V15 M16 12 A4 4 0 1 1 8 12 A4 4 0 1 1 16 12", 
    settings: "M10 2.5 H14 L14.7 5 L16.7 6.2 L19.3 5.6 L21.3 9 L19.5 10.9 V13.1 L21.3 15 L19.3 18.4 L16.7 17.8 L14.7 19 L14 21.5 H10 L9.3 19 L7.3 17.8 L4.7 18.4 L2.7 15 L4.5 13.1 V10.9 L2.7 9 L4.7 5.6 L7.3 6.2 L9.3 5 Z M15.5 12 A3.5 3.5 0 1 1 8.5 12 A3.5 3.5 0 1 1 15.5 12 Z",
    power: "M12 2.5 V11 M6.5 5.5 A8.5 8.5 0 1 0 17.5 5.5",
    brightness: "M16.5 12 A4.5 4.5 0 1 1 7.5 12 A4.5 4.5 0 1 1 16.5 12 Z M12 2 V4 M12 20 V22 M2 12 H4 M20 12 H22 M5 5 L6.4 6.4 M19 19 L17.6 17.6 M19 5 L17.6 6.4 M5 19 L6.4 17.6",
    leaf: "M6 18 C1 11 6 6 13 5 Q18 4 20 2.8 C21.5 13 18 22 6 18 Z M3 21 L14 10",
    lock: "M7 10 H17 Q20 10 20 13 V18 Q20 21 17 21 H7 Q4 21 4 18 V13 Q4 10 7 10 Z M7.5 10 V7 A4.5 4.5 0 0 1 16.5 7 V10 M12 14.5 V16.5",
    logout: "M10 3 H5 Q3 3 3 5 V19 Q3 21 5 21 H10 M9 12 H21 M16 7 L21 12 L16 17",
    reboot: "M4 10 A8.5 8.5 0 1 1 5.6 17.7 M4 4.5 V10 H9.5",
    sound: speaker + " M15 9 Q17.8 12 15 15 M18 5.8 Q24 12 18 18.2",
    soundOff: speaker + " M15 9 L21 15 M21 9 L15 15",
    mic: "M8.5 6 A3.5 3.5 0 0 1 15.5 6 V11 A3.5 3.5 0 0 1 8.5 11 Z M5 11 A7 7 0 0 0 19 11 M12 18 V22",
    micOff: "M8.5 8.5 V11 A3.5 3.5 0 0 0 14 14 M9.5 3.6 A3.5 3.5 0 0 1 15.5 6 V9.7 M5 11 A7 7 0 0 0 17 17 M18.7 13 Q19 12 19 11 M12 18 V22" + slash,
    wifi: "M2 8 Q12 -0.5 22 8 M5.4 11.6 Q12 6 18.6 11.6 M8.7 15.2 Q12 12.4 15.3 15.2 M11.8 19 H12.2",
    wifiMedium: "M5.4 11.6 Q12 6 18.6 11.6 M8.7 15.2 Q12 12.4 15.3 15.2 M11.8 19 H12.2",
    wifiWeak: "M8.7 15.2 Q12 12.4 15.3 15.2 M11.8 19 H12.2",
    offline: "M2 8 Q3.8 6.4 5.1 6 M9 4.2 Q16 2.7 22 8 M5.4 11.6 Q7 10.2 9 9.6 M14.8 9.5 Q17 10.1 18.6 11.6 M8.7 15.2 Q11.2 13.1 14 14.5 M11.8 19 H12.2" + slash,
    wired: "M5 3.5 H19 Q21 3.5 21 5.5 V18.5 Q21 20.5 19 20.5 H5 Q3 20.5 3 18.5 V5.5 Q3 3.5 5 3.5 Z M6.5 12 V14 H9 V17 H15 V14 H17.5 V12 M7.5 7 V9 M10.5 7 V9 M13.5 7 V9 M16.5 7 V9",
    cloud: "M6 19 H18 A4.5 4.5 0 1 0 17.4 10 A6.5 6.5 0 0 0 4.8 11 A4.1 4.1 0 0 0 6 19 Z",
    bluetooth: "M6 6.5 L17.5 17 L11.5 22 V2 L17.5 7 L6 17.5",
    bluetoothOff: "M11.5 6.2 V2 L17.5 7 L15 9.2 M12.5 11.5 L6 17.5 M11.5 13 V22 L17.5 17" + slash,
    battery: battery,
    charge: battery + " M11.5 9 L8.5 12.5 H12.5 L10 15",
    bell: "M4 17 Q6 14 6 11 V9 A6 6 0 0 1 18 9 V11 Q18 14 20 17 Z M10 20 Q12 22.5 14 20",
    quiet: "M20.7 14.1 A9 9 0 1 1 9.9 3.3 A8 8 0 0 0 20.7 14.1 Z",
    night_light: "M2 16H22 M5 20H19 M6 16A6 6 0 0 1 18 16 M12 3V6 M3.5 7.5L5.5 9.5 M20.5 7.5L18.5 9.5",

    close: "M5.5 5.5 L18.5 18.5 M18.5 5.5 L5.5 18.5",
    plus: "M5 12 H19 M12 5 V19",
    minus: "M5 12 H19",
    back: "M15 5.5 L8.5 12 L15 18.5",
    next: "M9 5.5 L15.5 12 L9 18.5",
    up: "M5.5 15 L12 8.5 L18.5 15",
    down: "M5.5 9 L12 15.5 L18.5 9",
    pin: "M8 3 H16 M9 3 V8 Q9 10 6 13 V15 H18 V13 Q15 10 15 8 V3 M12 15 V21",
    more: "M4.6 12 H5.4 M11.6 12 H12.4 M18.6 12 H19.4",
    check: "M4 12 L9.3 17.3 L20 6.6",
    enter: "M20 5 V12 Q20 14 18 14 H4 M9 9 L4 14 L9 19",
    search: "M17 10 A7 7 0 1 1 3 10 A7 7 0 1 1 17 10 Z M15 15 L21 21",
    reset: "M4 5 V10 H9 M4 10 A8.3 8.3 0 1 1 5.1 16.6",
    history: "M3 4 V9 H8 M3.4 9 A9 9 0 1 1 4.5 17 M12 7 V12 L15 14",
    calendar: "M5 5 H19 Q21 5 21 7 V19 Q21 21 19 21 H5 Q3 21 3 19 V7 Q3 5 5 5 Z M3 10 H21 M8 3 V7 M16 3 V7 M8 15 H10",
    clock: ring + " M12 7 V12 L15.5 14",
    info: ring + " M12 11 V16 M12 7.8 V8",
    trash: "M3.5 6 H20.5 M9 6 V3 H15 V6 M6 6 L7 19 Q7 21 9 21 H15 Q17 21 17 19 L18 6 M10 10 V17 M14 10 V17",
    edit: "M4 16 L16.6 3.4 Q17.8 2.2 19 3.4 L20.6 5 Q21.8 6.2 20.6 7.4 L8 20 L3 21 Z M14.5 5.5 L18.5 9.5",
    palette: "M12 3 A9 9 0 1 0 12 21 C16 21 10 15 16 15 H18 C24 15 21 3 12 3 Z M7.2 11 H7.5 M10.5 7.5 H10.8 M15.5 8 H15.8 M8.7 15.6 H9",
    panels: frame + " M3 9 H21 M10 9 V20",
    wallpaper: frame + " M3 17 L8 12 L12 16 L17 10.5 L21 15 M8 8 H8.3",
    modules: "M4 4 H10 V10 H4 Z M14 4 H20 V10 H14 Z M4 14 H10 V20 H4 Z M14 17 H20 M17 14 V20",
    phone: "M8 2 H16 Q19 2 19 5 V19 Q19 22 16 22 H8 Q5 22 5 19 V5 Q5 2 8 2 Z M10.5 18.5 H13.5",
    monitor: screen + " M12 17 V21 M8 21 H16",
    window: frame + " M3 9 H21",
    keyboard: "M5 5 H19 Q22 5 22 8 V16 Q22 19 19 19 H5 Q2 19 2 16 V8 Q2 5 5 5 Z M6 9 h.15 M10 9 h.15 M14 9 h.15 M18 9 h.15 M6 12 h.15 M10 12 h.15 M14 12 h.15 M18 12 h.15 M8 15 H16",
    effects: "M2 13 H6 L9.5 4 L14 20 L17.5 11 H22",
    biri: "M3 5 Q12 1 21 5 Q17 12 21 19 Q12 23 3 19 Q7 12 3 5 Z M10 12 H14 M12 10 V14",
    input: "M4 3 L11 21 L13.5 13.5 L21 11 Z",
    mouse: "M5 10 A7 7 0 0 1 19 10 V14 A7 7 0 0 1 5 14 Z M12 7 V10",
    touchpad: frame + " M3 15 H21 M12 15 V20",
    workspace: "M3 8 L12 3 L21 8 L12 13 Z M3 12 L12 17 L21 12 M3 16 L12 21 L21 16",
    autostart: "M12 3 A9 9 0 1 0 21 12 M10 14 L20 4 M14 4 H20 V10",
    rules: "M3 6 H6 M10 6 H21 M8 4 A2 2 0 1 1 8 8 A2 2 0 1 1 8 4 Z M3 12 H14 M18 12 H21 M16 10 A2 2 0 1 1 16 14 A2 2 0 1 1 16 10 Z M3 18 H6 M10 18 H21 M8 16 A2 2 0 1 1 8 20 A2 2 0 1 1 8 16 Z",

    pause: "M6 4.5 H9 V19.5 H6 Z M15 4.5 H18 V19.5 H15 Z",
    play: "M6 4 Q6 2.5 7.4 3.3 L20 11.2 Q21.3 12 20 12.8 L7.4 20.7 Q6 21.5 6 20 Z",
    previousTrack: "M19 4.5 V19.5 L8 12 Z M4.5 5 V19",
    nextTrack: "M5 4.5 V19.5 L16 12 Z M19.5 5 V19",
    music: "M10 17.5 A3.5 2.5 0 1 1 3 17.5 A3.5 2.5 0 1 1 10 17.5 V6 L21 4 V15.5 A3.5 2.5 0 1 1 14 15.5 A3.5 2.5 0 1 1 21 15.5",
    folder: "M3 7 Q3 5 5 5 H10 L12 7 H19 Q21 7 21 9 V17 Q21 19 19 19 H5 Q3 19 3 17 Z M3 10 H21",
    file: "M6 3 H14 L19 8 V21 H6 Z M14 3 V8 H19",
    command: frame + " M7 9 L10 12 L7 15 M13 15 H17",
    browser: ring + " M3 12 H21 M12 3 C6 8 6 16 12 21 C18 16 18 8 12 3 Z",
    send: "M3 10 L21 3 L17 21 L10 15 L16 9 L8 13 Z M10 15 L9 18",
    chat: "M5 16 A9 8 0 1 1 10 19.8 L4 21 Z M8 10 H16 M8 14 H13",
    code: "M7 7 L2.5 12 L7 17 M17 7 L21.5 12 L17 17 M14.2 4 L9.8 20"
};

function path(kind, muted) {
    if (!kind)
        return "";
    if (muted && paths[kind + "Off"])
        return paths[kind + "Off"];
    if (kind === "notifications")
        return paths.bell;
    return paths[kind] || paths.window;
}

pragma ComponentBehavior: Bound
import QtQuick
import "../design"

Glyph {
    id: task
    required property string appId
    required property var categories
    kind: {
        const id = appId.toLowerCase();
        if (id.includes("telegram")) return "send";
        if (categories.includes("FileManager")) return "folder";
        if (categories.includes("TerminalEmulator")) return "command";
        if (categories.includes("WebBrowser") || id.includes("firefox")) return "browser";
        if (categories.includes("Chat") || categories.includes("InstantMessaging")) return "chat";
        if (categories.includes("Development") || categories.includes("TextEditor")) return "code";
        if (categories.includes("Audio")) return "music";
        return "window";
    }
}

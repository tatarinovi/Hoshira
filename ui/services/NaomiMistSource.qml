pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// В пользовательской установке ui — ссылка на рабочую копию.
// Разрешаем её до перехода в соседний каталог сборки.
Process {
    id: lookup
    property url componentUrl
    running: true
    command: ["sh", "-c",
        'dir=$2; if [ -z "$dir" ]; then dir=$(realpath "$1/../target/naomi-mist") || exit 1; fi; '
        + 'test -r "$dir/native/libsoraemist.so" && realpath -e "$dir/Mist.qml"',
        "naomi-mist", Quickshell.shellDir, Quickshell.env("SORAE_MIST_DIR") ?? ""]
    stdout: StdioCollector {
        onStreamFinished: {
            const path = text.trim();
            if (path.startsWith("/"))
                lookup.componentUrl = "file://" + path.split("/").map(encodeURIComponent).join("/");
            else console.warn("Naomi Mist — требуется сборка tools/build-mist");
        }
    }
}

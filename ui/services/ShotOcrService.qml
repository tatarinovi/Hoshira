pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// One instance per OCR dialog. The PNG stays in the private freeze directory.
Scope {
    id: service
    required property string path
    readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share"
    readonly property string personal: dataHome + "/sorae/tessdata"
    property var models: []
    property int index: 0
    property string error: ""
    property bool discovering: true
    property bool reading: false
    readonly property bool busy: discovering || reading
    signal recognized(string text)

    function label(code: string): string {
        return ({"rus+eng":"Русский + English",rus:"Русский",eng:"English",deu:"Deutsch",
            spa:"Español",fra:"Français",ita:"Italiano",ukr:"Українська"})[code] ?? code;
    }
    function addModels(list: string, dir: string): void {
        const names = list.split(/\r?\n/).map(s => s.trim()).filter(s =>
            /^[a-zA-Z0-9_]+(\/[a-zA-Z0-9_]+)?$/.test(s) && s !== "osd" && s !== "equ");
        if (names.includes("eng") && names.includes("rus")) names.unshift("rus+eng");
        const next = models.slice();
        for (const code of names) {
            if (!next.some(entry => entry.code === code))
                next.push({code, dir});
        }
        models = next.sort((a,b) => Number(b.code === "rus+eng") - Number(a.code === "rus+eng"));
    }
    function discover(): void {
        error = "";
        models = [];
        index = 0;
        discovering = true;
        systemModels.running = true;
    }
    function recognize(): void {
        if (reading || !models[index]) return;
        error = "";
        const model = models[index];
        const options = model.dir ? ["--tessdata-dir", model.dir] : [];
        reader.command = ["env", "OMP_THREAD_LIMIT=2", "timeout", "-k", "1", "20", "tesseract", path, "stdout", ...options,
                          "-l", model.code, "--psm", "6"];
        reading = true;
        reader.running = true;
    }
    Component.onCompleted: discover()
    Process {
        id: systemModels
        command: ["timeout", "4", "tesseract", "--list-langs"]
        stdout: StdioCollector { id: installed }
        onExited: code => {
            if (code === 127 || code === 126) {
                service.error = "Tesseract недоступен. Проверьте установку программы.";
                service.discovering = false;
                return;
            }
            if (!code) service.addModels(installed.text, "");
            personalModels.running = true;
        }
    }
    Process {
        id: personalModels
        // Tesseract cannot enumerate a missing directory. Pass paths as argv only.
        command: ["sh", "-c", 'if [ -d "$1" ]; then exec timeout 4 tesseract --list-langs --tessdata-dir "$1"; fi',
                  "sorae-ocr", service.personal]
        stdout: StdioCollector { id: localList }
        onExited: code => {
            if (!code) service.addModels(localList.text, service.personal);
            if (service.models.length) service.recognize();
            else service.error = "Языки не найдены. Установите языковые данные Tesseract.";
            service.discovering = false;
        }
    }
    Process {
        id: reader
        stdout: StdioCollector { id: output }
        onExited: code => {
            if (code === 124 || code === 137)
                service.error = "Превышено время ожидания. Выделите меньшую область.";
            else if (code !== 0)
                service.error = "Не удалось распознать текст. Проверьте язык и повторите попытку.";
            else if (!output.text.trim())
                service.error = "Текст не найден. Попробуйте другой язык или измените выделение.";
            else
                service.recognized(output.text.replace(/\r?\n$/, ""));
            service.reading = false;
        }
    }
}

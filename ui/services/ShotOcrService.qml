pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// One instance per OCR dialog. The PNG stays in the private freeze directory.
Scope {
    id: service
    required property string path
    required property string executable
    property var directions: []
    property string translated: ""
    property string translationIssue: ""
    readonly property bool translating: translator.running
    readonly property bool listing: catalogue.running
    function translate(direction: string, text: string): void {
        if (!directions.includes(direction) || !text.trim() || busy || translating) return;
        translated = "";
        translationIssue = "";
        if (Array.from(text).length > 8000) {
            translationIssue = Tr.t("shotOcrService.translationLengthLimit");
            return;
        }
        translator.command = [executable, "translate", direction];
        translator.input = text;
        translator.stdinEnabled = true;
        translator.running = true;
    }
    Process {
        id: catalogue
        command: [service.executable, "models", "list"]
        running: !!service.executable
        stdout: StdioCollector { id: modelsReply }
        onExited: {
            try {
                const reply = JSON.parse(modelsReply.text);
                service.directions = reply.models.filter(m => m.installed && ["en_ru","ru_en"].includes(m.id)).map(m => m.id);
            } catch (_) {
                service.translationIssue = Tr.t("shotOcrService.failedCheckModels");
            }
        }
    }
    Process {
        id: translator
        property string input: ""
        stdout: StdioCollector { id: translatedReply }
        onStarted: {
            write(input);
            input = "";
            stdinEnabled = false;
        }
        onExited: {
            input = "";
            try {
                const reply = JSON.parse(translatedReply.text);
                if (reply.ok && reply.text) service.translated = reply.text;
                else service.translationIssue = reply.error?.message || Tr.t("shotOcrService.reply");
            } catch (_) {
                service.translationIssue = Tr.t("shotOcrService.localTranslationUnavailable");
            }
        }
    }
    readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share"
    readonly property string personal: dataHome + "/hoshira/tessdata"
    property var models: []
    property int index: 0
    property string error: ""
    property bool discovering: true
    property bool reading: false
    readonly property bool busy: discovering || reading
    signal recognized(string text)

    function label(code: string): string {
        return ({"rus+eng":Tr.t("shotOcrService.english"),rus:Tr.t("common.russian"),eng:"English",deu:"Deutsch",
            spa:"Español",fra:"Français",ita:"Italiano",ukr:Tr.t("common.ukrainian")})[code] ?? code;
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
                service.error = Tr.t("shotOcrService.tesseractUnavailableCheckPrograms");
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
                  "hoshira-ocr", service.personal]
        stdout: StdioCollector { id: localList }
        onExited: code => {
            if (!code) service.addModels(localList.text, service.personal);
            if (service.models.length) service.recognize();
            else service.error = Tr.t("shotOcrService.foundDataTesseract");
            service.discovering = false;
        }
    }
    Process {
        id: reader
        stdout: StdioCollector { id: output }
        onExited: code => {
            if (code === 124 || code === 137)
                service.error = Tr.t("shotOcrService.timeTimeout");
            else if (code !== 0)
                service.error = Tr.t("shotOcrService.failedRecognizeTextCheckLanguage");
            else if (!output.text.trim())
                service.error = Tr.t("shotOcrService.textTryLanguageSelection");
            else
                service.recognized(output.text.replace(/\r?\n$/, ""));
            service.reading = false;
        }
    }
}

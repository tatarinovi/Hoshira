pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: editor
    required property var source
    required property string section
    required property string fallback
    readonly property bool global: section === "animation"
    readonly property string path: section + ".curve"
    readonly property string curve: source.get(path, fallback)
    readonly property var springs: source.get("animation.springs", {})
    readonly property var beziers: source.get("animation.beziers", {})
    readonly property bool spring: curve.startsWith("spring:")
    readonly property bool timed: !spring && !Object.keys(springs).includes(curve)
    readonly property bool bezier: curve.split(",").length === 4
    readonly property string defaultSpring: "spring:1,900"
    readonly property string defaultBezier: "0.25,0.1,0.25,1"
    Layout.fillWidth: true
    spacing: Math.max(6, Tokens.gap)

    UmbrielMotionChoices {
        id: curves
        objectName: editor.path
        title: editor.global ? "Общая кривая" : "Кривая перехода"
        canReset: editor.source.has(editor.path)
        current: editor.spring ? editor.defaultSpring : editor.bezier ? editor.defaultBezier : editor.curve
        options: {
            const values = [
                ["linear", "Линейная"], ["ease", "Плавная"], ["easein", "Разгон"],
                ["easeout", "Замедление"], ["easeinout", "Разгон и торможение"],
                ["snappy", "Резкая"], ["bounce", "Отскок"], ["elastic", "Упругая"],
                [editor.defaultSpring, "Пружина"], [editor.defaultBezier, "Безье"]
            ];
            for (const name of Object.keys(editor.springs)) values.push([name, "Пружина · " + name]);
            for (const name of Object.keys(editor.beziers)) values.push([name, "Безье · " + name]);
            if (current && !values.some(item => item[0] === current)) values.push([current, current]);
            return values;
        }
        onChosen: value => {
            if (value !== current) editor.source.set(editor.path, value);
        }
        onReset: editor.source.reset(editor.path)
    }
    PageText {
        visible: !editor.curve || !editor.timed
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: !editor.curve ? "У каждого перехода своя встроенная кривая. Общая кривая заменит их, сохранив индивидуальные настройки."
            : "Пружина сама определяет длительность. При затухании меньше 1 окно пройдёт чуть дальше цели и вернётся."
    }
    Repeater {
        model: editor.spring ? 2 : 0
        MotionValue {
            required property int index
            objectName: editor.path + (index ? "-stiffness" : "-damping")
            title: index ? "Жёсткость" : "Затухание"
            current: Number(editor.curve.slice(7).split(",")[index])
            minimum: index ? 1 : 0.01
            maximum: index ? 10000 : 5
            step: index ? 1 : 0.01
            decimals: 3
            suffix: ""
            resetValue: index ? 900 : 1
            onEdited: value => {
                const pair = editor.curve.slice(7).split(",");
                pair[index] = String(value);
                editor.source.set(editor.path, "spring:" + pair.join(","));
            }
        }
    }
    ColumnLayout {
        visible: editor.bezier
        Layout.fillWidth: true
        Field {
            id: coordinates
            objectName: editor.path + "-bezier"
            Layout.fillWidth: true
            Accessible.name: "Координаты кривой Безье"
            text: editor.bezier ? editor.curve : ""
            selectByMouse: true
            readonly property bool valid: {
                const points = text.split(",");
                return points.length === 4 && points.every((part, i) =>
                    /^[+-]?(?:\d+\.?\d*|\.\d+)$/.test(part.trim()) && Number.isFinite(Number(part))
                    && (i % 2 === 1 || (Number(part) >= 0 && Number(part) <= 1)));
            }
            color: valid ? Tokens.text : Tokens.warning
            onEditingFinished: {
                if (valid && text !== editor.curve)
                    editor.source.set(editor.path, text.split(",").map(part => part.trim()).join(","));
                text = Qt.binding(() => editor.bezier ? editor.curve : "");
            }
            Keys.onEscapePressed: text = Qt.binding(() => editor.bezier ? editor.curve : "")
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: coordinates.valid ? Tokens.muted : Tokens.warning
            text: "Введите x₁, y₁, x₂, y₂ через запятую. Значения x от 0 до 1. Для дробной части используйте точку."
        }
    }
    UmbrielMotionNumber {
        visible: editor.global || editor.timed
        source: editor.source
        path: editor.section + ".duration_ms"
        title: editor.global ? "Длительность без пружины" : "Длительность"
        fallback: editor.global ? 250 : editor.source.get("animation.duration_ms", 250)
        minimum: 1
        maximum: 10000
        suffix: " мс"
    }
}

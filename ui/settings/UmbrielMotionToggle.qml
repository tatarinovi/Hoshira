import QtQuick

SettingToggle {
    required property var source
    required property string path
    required property bool fallback
    objectName: path
    current: source.get(path, fallback)
    resetValue: source.inherited(path, fallback)
    resetHint: resetValue ? "Без переопределения · включено" : "Без переопределения · выключено"
    onEdited: value => {
        if (value === resetValue) source.reset(path);
        else source.set(path, value);
    }
}

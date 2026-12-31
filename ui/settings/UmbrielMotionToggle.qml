import "../i18n/Tr.js" as Tr
import QtQuick

SettingToggle {
    required property var source
    required property string path
    required property bool fallback
    objectName: path
    current: source.get(path, fallback)
    resetValue: source.inherited(path, fallback)
    resetHint: resetValue ? Tr.t("umbrielMotionToggle.withoutEnabled") : Tr.t("umbrielMotionToggle.without")
    onEdited: value => {
        if (value === resetValue) source.reset(path);
        else source.set(path, value);
    }
}

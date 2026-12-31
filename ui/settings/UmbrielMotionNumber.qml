import "../i18n/Tr.js" as Tr
import QtQuick

MotionValue {
    required property var source
    required property string path
    required property real fallback
    property bool percent: false
    objectName: path
    suffix: percent ? " %" : ""

    function displayValue(value: real): real {
        return percent ? Number((value * 100).toFixed(6)) : value;
    }

    current: displayValue(source.get(path, fallback))
    resetValue: displayValue(source.inherited(path, fallback))
    resetHint: Tr.t("umbrielMotionNumber.without") + resetValue + suffix
    onEdited: value => {
        if (value === resetValue) source.reset(path);
        else source.set(path, percent ? Number((value / 100).toFixed(8)) : value);
    }
}

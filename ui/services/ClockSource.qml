import QtQuick
import Quickshell

SystemClock {
    required property bool showSeconds
    property bool twelveHour: false
    property bool widgetSeconds:false
    precision: showSeconds || widgetSeconds ? SystemClock.Seconds : SystemClock.Minutes
    function formatTime(seconds:bool):string {
        return Qt.formatTime(date, twelveHour ? (seconds ? "h:mm:ss AP" : "h:mm AP") : (seconds ? "HH:mm:ss" : "HH:mm"));
    }
    readonly property string formatted: formatTime(showSeconds)
}

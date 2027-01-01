import QtQuick

// A board and the performance popup share one request stream per CoreLink.
QtObject {
    required property var link
    Component.onCompleted: link.performanceClients++
    Component.onDestruction: if (link) link.performanceClients--
}

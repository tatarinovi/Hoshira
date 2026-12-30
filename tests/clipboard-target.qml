import QtQuick
import Quickshell
import "services"
import "layout"
import Quickshell.Io
ShellRoot {
    CoreLink { id: core }
    Window {
        id: target
        visible: true
        width: 400; height: 150
        title: "Test paste target"
        TextInput {
            id: field
            anchors.fill: parent
            focus: true
        }
    }
    Window {
        id: other
        title: "Other window"
        visible: false
        width: 250; height: 100
        TextInput {id: second; anchors.fill: parent; focus: true}
    }
    IpcHandler {
        target: "test"
        function switchTarget():void {other.visible=true}
        function changed():bool {return second.text.length > 0}
        function copy():void {Quickshell.clipboardText="Hoshira-paste-123"}
        function value():string {return field.text}
    }
    ClockSource { id:clock; showSeconds:false }
    DesktopTools {id:tools;link:core;activeOutput:Quickshell.screens[0].name;timeSource:clock;weather:({});media:({})}
}

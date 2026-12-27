pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"

Rectangle {
    id: face
    required property var spec
    required property var clock
    required property var weather
    required property var media
    readonly property string kind: spec.kind
    readonly property real labelScale:Math.max(0.82,Math.min(2.6,height/136,Math.sqrt(Math.max(0,width*height)/(260*158))))
    readonly property date today: clock.date
    readonly property var player: media.player
    readonly property var locale: Qt.locale("ru_RU")
    radius: Math.min(24,Tokens.radius+6)
    color: Qt.alpha(Tokens.tint,spec.opacity/100)
    clip:kind!=="visualizer"
    component Line: Text {
        color: Tokens.text
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        textFormat: Text.PlainText
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth:true
    }
    Loader {
        anchors.fill: parent
        active: face.kind === "visualizer" && face.visible && !!face.Window.window?.visible
        sourceComponent: AudioVisualizer {
            objectName: "audioVisualizer"
            spec: face.spec
        }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins:12
        spacing:4
        visible: face.kind!=="note" && face.kind!=="visualizer"
        Item { Layout.fillHeight:true }
        Line {
            objectName:"widgetWeekday"
            visible:face.kind!=="clock" || (face.spec.show_weekday ?? true)
            color:Tokens.accent
            font.pixelSize:face.kind==="clock"?Math.round(Tokens.body*face.labelScale):Tokens.body
            fontSizeMode:Text.HorizontalFit
            minimumPixelSize:10
            font.weight: Font.DemiBold
            text: {
                switch (face.kind) {
                case "clock": return face.locale.toString(face.today,"dddd");
                case "calendar": return face.locale.toString(face.today,"MMMM yyyy");
                case "music": return face.player?.trackArtist || "Музыка";
                case "weather": return face.weather.place || "Погода";
                default: return "";
                }
            }
        }
        Line {
            font.family: face.kind==="music" ? Tokens.headingFont : Tokens.numberFont
            font.weight:Font.Medium
            font.pixelSize: face.kind==="music" ? Tokens.title : Math.min(80,face.height*0.36)
            fontSizeMode:Text.HorizontalFit
            minimumPixelSize:14
            text: {
                switch (face.kind) {
                case "clock": return face.clock.formatTime(face.spec.show_seconds ?? face.clock.showSeconds);
                case "calendar": return face.locale.toString(face.today,"dd");
                case "weather": return face.weather.temperature===null ? "—" : Math.round(face.weather.temperature)+"°";
                case "music": return face.player?.trackTitle || "Нет воспроизведения";
                default: return "";
                }
            }
        }
        Line {
            objectName:"widgetDate"
            visible:face.kind!=="music" && (face.kind!=="clock" || (face.spec.show_date ?? true))
            color:Tokens.muted
            font.pixelSize:face.kind==="clock"?Math.round(Tokens.caption*face.labelScale):Tokens.caption
            fontSizeMode:Text.HorizontalFit
            minimumPixelSize:10
            text: face.kind==="weather" ? (face.weather.issue || face.weather.summary || (face.weather.loading ? "Обновление…" : "Укажите город в настройках")) :
                face.kind==="calendar" ? face.locale.toString(face.today,"dddd") : face.locale.toString(face.today,"d MMMM")
        }
        RowLayout {
            // Transport controls stay available on the desktop.
            visible:face.kind==="music" && !!face.player
            Layout.alignment:Qt.AlignHCenter
            Repeater {
                model:["previousTrack",face.media.playing?"pause":"play","nextTrack"]
                ActionButton {
                    required property string modelData
                    required property int index
                    implicitWidth:38
                    leadingGlyph:modelData
                    Accessible.name:["Предыдущий","Пауза или воспроизведение","Следующий"][index]
                    enabled:!!face.player && [face.player.canGoPrevious,face.player.canTogglePlaying,face.player.canGoNext][index]
                    onClicked: {
                        if(index===0) face.player.previous();
                        else if(index===1) face.player.togglePlaying();
                        else face.player.next();
                    }
                }
            }
        }
        Item {Layout.fillHeight:true}
    }
    Flickable {
        visible: face.kind==="note"
        anchors.fill:parent
        anchors.margins:16
        clip:true
        contentHeight:note.implicitHeight
        boundsBehavior:Flickable.StopAtBounds
        Text {
            id:note
            width:parent.width
            wrapMode:Text.Wrap
            textFormat:Text.PlainText
            color:Tokens.text
            text:face.spec.text || "Заметка"
            font.family:Tokens.uiFont
            font.pixelSize:Tokens.body+2
        }
    }
}

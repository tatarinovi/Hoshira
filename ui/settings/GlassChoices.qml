pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: row
    required property url wallpaperUrl
    required property string current
    signal chosen(string material)
    readonly property string title: "Материал стекла"
    readonly property var options: [
        ["classic", "Классика", "Ровный оттенок без бликов"],
        ["frost", "Иней", "Мягкий свет и мелкая матовая фактура"],
        ["lens", "Линза", "Кромка преломляет рисунок обоев"],
        ["prism", "Призма", "Цветные блики вдоль кромки"]
    ]
    spacing: 6
    Layout.fillWidth: true

    RowLayout {
        PageText { text: row.title; color: Tokens.text; font.pixelSize: Tokens.body; Layout.fillWidth: true }
        ResetButton {
            field: row.title
            hint: row.options[0][1]
            enabled: row.current !== "classic"
            onClicked: row.chosen("classic")
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: width >= 460 + Tokens.delta * 20 ? 4 : 2
        columnSpacing: 8
        rowSpacing: 8
        Repeater {
            model: row.options
            ActionButton {
                id: option
                required property var modelData
                readonly property string material: modelData[0]
                objectName: "glass-" + material
                text: modelData[1]
                selected: row.current === material
                Accessible.checked: selected
                Accessible.description: modelData[2]
                onClicked: row.chosen(material)
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 92 + Tokens.delta
                padding: 6
                contentItem: ColumnLayout {
                    spacing: 5
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        clip: true
                        Image {
                            id: sample
                            anchors.fill: parent
                            source: row.visible ? row.wallpaperUrl : ""
                            asynchronous: true
                            retainWhileLoading: true
                            sourceSize: Qt.size(360, 180)
                            fillMode: Image.PreserveAspectCrop
                        }
                        Glass {
                            anchors.centerIn: parent
                            width: Math.max(0, parent.width - 16)
                            height: 36
                            radius: height / 2
                            wallpaper: sample
                            material: option.material
                            Text {
                                anchors.centerIn: parent
                                text: "18:42"
                                font.family: Tokens.numberFont
                                font.pixelSize: Tokens.label
                                font.weight: Font.DemiBold
                                color: Tokens.text
                            }
                        }
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 4
                        Glyph { visible: option.selected; kind: "check"; size: 15; ink: Tokens.accent }
                        PageText {
                            text: option.text
                            color: Tokens.text
                            font.weight: option.selected ? Font.DemiBold : Font.Medium
                        }
                    }
                }
            }
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: GraphicsInfo.api === GraphicsInfo.Software
            ? "При программной отрисовке доступно только классическое стекло."
            : row.options.find(o => o[0] === row.current)?.[2] ?? ""
    }
}

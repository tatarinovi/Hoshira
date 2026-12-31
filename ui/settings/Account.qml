pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtCore
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property UserAccount account: link.account
    spacing: 16
    Component.onCompleted: account.refresh()
    PathPicker {
        id: picker
        imageTitle: Tr.t("account.profilePng")
        extensions: ["*.png"]
        onChosen: location => page.account.setAvatar(pathOf(location))
    }
    SettingsGroup {
        heading: Tr.t("account.profilePicture")
        icon: "account"
        RowLayout {
            spacing: 16
            Rectangle {
                implicitWidth: 84
                implicitHeight: 84
                radius: 24
                color: Tokens.panelSelection
                PageText {
                    visible: photo.status !== Image.Ready
                    anchors.centerIn: parent
                    heading: true
                    font.pixelSize: 32
                    text: page.account.username.charAt(0).toUpperCase()
                }
                Image {
                    id: photo
                    anchors.fill: parent
                    source: page.account.avatar
                    cache: false
                    asynchronous: true
                    sourceSize: Qt.size(192,192)
                    fillMode: Image.PreserveAspectFit
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                PageText {
                    Layout.fillWidth: true
                    text: page.account.username
                    heading: true
                    font.pixelSize: Tokens.title
                    elide: Text.ElideRight
                }
                PageText {
                    Layout.fillWidth: true
                    text: page.account.hostname
                    font.pixelSize: Tokens.caption
                    elide: Text.ElideRight
                }
            }
            ActionButton {
                text: Tr.t("account.edit")
                Accessible.description: Tr.t("account.chooseImagePng")
                leadingGlyph: "wallpaper"
                enabled: !page.account.busy
                onClicked: picker.browse(StandardPaths.writableLocation(StandardPaths.PicturesLocation), false)
            }
        }
    }
    SettingsGroup {
        heading: Tr.t("common.password")
        icon: "lock"
        description: Tr.t("account.selectKdeAccount")
        ActionButton {
            text: Tr.t("account.editPassword")
            onClicked: page.account.manage()
        }
    }
    PageText {
        Layout.fillWidth: true
        visible: !!text
        text: page.account.issue
        color: Tokens.warning
        wrapMode: Text.Wrap
    }
}

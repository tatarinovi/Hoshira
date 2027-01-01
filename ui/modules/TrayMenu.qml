pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import "../design"
import "../services"
import "../layout"

PanelPopup {
    id: popup
    required property var handle
    padding: 6
    width: 232
    readonly property var current: stack.currentItem
    readonly property int menuHeight: current?.rowsHeight ?? 0
    height: Math.max(44, Math.min(parent.Screen.height - 112, menuHeight + 2 * padding))
    contentReady: menuHeight > 0
    // Never leave an invisible modal grab when an application returns no items.
    Timer {
        running: popup.visible && !popup.contentReady
        interval: 800
        onTriggered: popup.close()
    }
    onAboutToShow: if (!stack.depth)
        stack.push(page, { handle: handle }, StackView.Immediate)
    onOpened: current?.restoreFocus()
    onClosed: stack.clear(StackView.Immediate)
    onHandleChanged: if (!handle)
        close()
    contentItem: StackView {
        id: stack
    }
    Component {
        id: page
        ListView {
            id: list
            interactive: contentHeight > height
            layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: false
            function moveFocus(step: int): void {
                for (let n = 0; n < count; ++n) {
                    const next = (currentIndex + step * (n + 1) + count) % count;
                    const entry = source.entries[next];
                    if (entry?.enabled && !entry.isSeparator) {
                        currentIndex = next;
                        positionViewAtIndex(next, ListView.Contain);
                        currentItem?.forceActiveFocus(Qt.TabFocusReason);
                        return;
                    }
                }
                if (stack.depth > 1) headerItem.forceActiveFocus(Qt.TabFocusReason);
                else forceActiveFocus();
            }
            function restoreFocus(): void {
                if (stack.currentItem !== list || !popup.visible) return;
                if (!currentItem?.enabled) currentIndex = -1;
                moveFocus(currentIndex < 0 ? 1 : 0);
            }
            onCountChanged: Qt.callLater(restoreFocus)
            StackView.onActivated: {
                if (popup.opened && !Tokens.reducedMotion) appear.restart();
                Qt.callLater(restoreFocus);
            }
            Keys.onDownPressed: moveFocus(1)
            Keys.onUpPressed: moveFocus(-1)
            Keys.onLeftPressed: if (stack.depth > 1) stack.pop(StackView.Immediate)
            Keys.onEscapePressed: {
                if (stack.depth > 1) stack.pop(StackView.Immediate);
                else popup.close();
            }
            NumberAnimation { id: appear; target: list; property: "opacity"; from: 0.1; to: 1; duration: Tokens.fade; easing.type: Easing.OutCubic }
            required property var handle
            readonly property int rowsHeight: source.entries.reduce((total,row) =>
                total + (row.isSeparator ? 8 : Tokens.itemHeight), stack.depth > 1 ? Tokens.itemHeight : 0)
            clip: true
            TrayMenuSource {
                id: source
                menu: list.handle
            }
            model: source.entries
            header: ActionButton {
                visible: stack.depth > 1
                height: visible ? Tokens.itemHeight : 0
                width: list.width
                text: Tr.t("common.back")
                leadingGlyph: "back"
                onClicked: stack.pop(StackView.Immediate)
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
            }
            delegate: AbstractButton {
                id: action
                required property int index
                required property var modelData
                width: list.width
                height: modelData.isSeparator ? 8 : Tokens.itemHeight
                enabled: modelData.enabled && !modelData.isSeparator
                hoverEnabled: true
                text: modelData.text
                Keys.onRightPressed: if (modelData.hasChildren) click()
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
                Accessible.role: Accessible.MenuItem
                Accessible.name: text
                onActiveFocusChanged: if (activeFocus) list.currentIndex = index
                onClicked: {
                    list.currentIndex = index;
                    if (modelData.hasChildren)
                        stack.push(page, {
                            handle: modelData
                        }, StackView.Immediate);
                    else {
                        source.trigger(modelData);
                        popup.close();
                    }
                }
                background: HoverFill {
                    targetColor: action.down ? Tokens.selected : action.hovered ? Tokens.hover : "transparent"
                    border.width: action.activeFocus ? 1 : 0
                    border.color: Tokens.focusRing
                    radius: Tokens.corner(Tokens.gap)
                }
                contentItem: Item {
                    Rectangle {
                        visible: action.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width - 12
                        height: 1
                        color: Tokens.islandBorder
                    }
                    Glyph {
                        id: tick
                        visible: action.modelData.checkState === Qt.Checked
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        kind: "check"
                        ink: Tokens.accent
                        size: 18
                    }
                    Glyph {
                        id: arrow
                        visible: action.modelData.hasChildren
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        kind: "next"
                        size: 16
                    }
                    Text {
                        font.family: Tokens.uiFont
                        font.pixelSize: Tokens.body
                        anchors.fill: parent
                        anchors.leftMargin: tick.visible ? 26 : 8
                        anchors.rightMargin: arrow.visible ? 26 : 8
                        text: action.text
                        textFormat: Text.PlainText
                        verticalAlignment: Text.AlignVCenter
                        color: action.enabled ? Tokens.text : Tokens.muted
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}

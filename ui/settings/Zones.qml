pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../design"
import "Navigation.js" as Nav
import "../layout/PanelLayout.js" as Panels
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    enabled: link.ready
    spacing: 16
    readonly property bool line: link.panelMode === "line"
    readonly property var layouts: line ? link.lineLayouts : link.layouts
    onLineChanged: {
        chosen = "";
        if (dragging) cancelDrag();
    }
    readonly property var labels: Nav.indicators.reduce((result, pair) => { result[pair[0]] = pair[1]; return result; }, Object.assign(line ? {
        start: Tr.t("zones.start"), clock: Tr.t("zones.lineClock"), player: Tr.t("common.player"),
        weather: Tr.t("common.weather"), activities: Tr.t("zones.activities")
    } : {island: Tr.t("common.island"), tasks: Tr.t("common.apps")}, {
        workspaces: Tr.t("common.workspaces"), tray: Tr.t("zones.tray"),
        ai_usage: Tr.t("common.limits"), keyboard: Tr.t("common.layout"), control: Tr.t("common.centerControls"), notifications: Tr.t("common.notifications")
    }))
    readonly property var zones: line ? ["top_left", "top_midleft", "top_center", "top_midright", "top_right"] : ["top_left", "top_center", "top_right", "bottom_left", "bottom_center", "bottom_right"]
    readonly property var titles: line ? [
        Tr.t("zones.left"), Tr.t("zones.midLeft"), Tr.t("common.center"), Tr.t("zones.midRight"), Tr.t("zones.right")
    ] : [Tr.t("common.topLeft"), Tr.t("zones.topCenter"), Tr.t("common.topRight"), Tr.t("common.bottomLeft"), Tr.t("zones.bottomCenter"), Tr.t("common.bottomRight")]
    readonly property var presets: line ? [
        {title: Tr.t("zones.standard"), layout: Panels.lineDefault()},
        {title: Tr.t("zones.minimum"), layout: {top_left:["start","workspaces"], top_center:["clock"], top_right:["keyboard","sound","control","notifications"]}}
    ] : [
        {title: Tr.t("zones.standard"), layout: {top_left:["workspaces"], top_center:["island"], top_right:["tray","keyboard","status_icons","ai_usage","control"], bottom_center:["tasks"], bottom_right:["notifications"]}},
        {title: Tr.t("zones.topPanel"), layout: {top_left:["workspaces","tasks"], top_center:["island"], top_right:["tray","notifications","keyboard","status_icons","ai_usage","control"]}},
        {title: Tr.t("zones.minimum"), layout: {top_center:["island"], top_right:["keyboard","status_icons","ai_usage","control"]}}
    ]
    readonly property var placement: Panels.expand(layouts[outputs.output] ?? layouts["*"] ?? ({}), link.preferences)
    readonly property var hiddenModules: Object.keys(labels).filter(name => !location(name))
    property string chosen: ""
    readonly property string current: location(chosen)
    readonly property var group: placement[current] ?? []
    readonly property int position: group.indexOf(chosen)
    property string dragging: ""
    property string destination: ""
    property int insertion: -1
    property point pointer
    property Flickable viewport
    property point viewportPointer

    function location(name: string): string {
        return zones.find(zone => placement[zone]?.includes(name)) ?? "";
    }
    function save(layout: var): void {
        const map = Object.assign({}, layouts);
        if (layout)
            map[outputs.output] = layout;
        else
            delete map[outputs.output];
        link.send({v: 1, op: "set", key: line ? "line_layouts" : "layouts", value: map});
    }
    function move(name: string, zone: string, index: int): void {
        if (!name || !zone)
            return;
        const next = {};
        for (const key of zones) {
            const list = (placement[key] ?? []).filter(item => item !== name);
            if (key === zone)
                list.splice(index < 0 ? list.length : index, 0, name);
            if (list.length)
                next[key] = list;
        }
        chosen = name;
        save(next);
    }
    signal locateDrop(point position)
    function updateDrop(position: point): void {
        pointer = position;
        destination = hiddenBox.contains(hiddenBox.mapFromItem(page, pointer)) ? "hidden" : "";
        insertion = -1;
        locateDrop(pointer);
    }
    // Keep the drop target under a stationary cursor as the page scrolls.
    Timer {
        interval: 16
        repeat: true
        running: !!page.dragging && !!page.viewport
        onTriggered: {
            const view = page.viewport;
            const y = page.viewportPointer.y;
            const delta = Math.max(-12, Math.min(12, (Math.min(0, y - 48) + Math.max(0, y - view.height + 48)) / 4));
            if (!delta || (delta > 0 && page.destination === "hidden")) return;
            const next = Math.max(0, Math.min(view.contentHeight - view.height, view.contentY + delta));
            if (next === view.contentY) return;
            view.contentY = next;
            page.updateDrop(page.mapFromItem(view, page.viewportPointer));
        }
    }
    function cancelDrag(): void {
        dragging = "";
        destination = "";
        viewport = null;
    }
    FontMetrics {
        id: moduleFont
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
        font.weight: Font.DemiBold
    }
    component ZoneLabel: Text {
        id: label
        required property ActionButton button
        text: button.text
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
        font.weight: button.selected ? Font.DemiBold : Font.Medium
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: Tokens.text
        Hint {
            // Reordering a zone can destroy its delegates while the hint is open.
            popupType: Controls.Popup.Item
            showing: label.truncated && (label.button.hovered || label.button.visualFocus)
            text: label.text
        }
    }
    component ModuleButton: ActionButton {
        id: chip
        required property string modelData
        text: page.labels[modelData]
        contentItem: ZoneLabel { button: chip }
        selected: page.chosen === modelData
        Accessible.selectable: true
        Accessible.selected: selected
        implicitHeight: Math.max(32, contentItem.implicitHeight + 8)
        readonly property string symbol: ({control:"rules", notifications:"bell", tasks:"window", keyboard:"keyboard"})[modelData] ?? (Panels.icons.includes(modelData) ? modelData : "")
        // Keep the drag handle. A long word takes precedence over its optional icon.
        readonly property real longestWord: Math.max(...text.split(" ").map(word => moduleFont.advanceWidth(word)))
        readonly property bool hasIcon: !!symbol && width >= longestWord + 38 + rightPadding
        leftPadding: hasIcon ? 38 : 18
        Glyph {
            visible: chip.hasIcon
            kind: chip.symbol
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            size: 16
            ink: Tokens.muted
        }
        rightPadding: 5
        implicitWidth: contentItem.implicitWidth + (symbol ? 38 : 18) + rightPadding
        opacity: page.dragging === modelData ? 0.4 : 1
        onClicked: page.chosen = selected ? "" : modelData
        Grid {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            columns: 2
            spacing: 2
            Repeater {
                model: 6
                Rectangle { width: 2; height: 2; radius: 1; color: Tokens.divider }
            }
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property point origin
            onPressed: mouse => origin = Qt.point(mouse.x, mouse.y)
            onPositionChanged: mouse => {
                if (!pressed || (!page.dragging && Math.hypot(mouse.x - origin.x, mouse.y - origin.y) < Tokens.style.startDragDistance))
                    return;
                if (!page.dragging) {
                    let item = page.parent;
                    while (item && !(item instanceof Flickable)) item = item.parent;
                    page.viewport = item as Flickable;
                    page.viewport?.cancelFlick();
                    page.dragging = chip.modelData;
                }
                page.viewportPointer = mapToItem(page.viewport, mouse.x, mouse.y);
                page.updateDrop(mapToItem(page, mouse.x, mouse.y));
            }
            onReleased: {
                if (page.dragging) {
                    const source = page.placement[page.destination]?.indexOf(chip.modelData) ?? -1;
                    const adjust = source >= 0 && source < page.insertion;
                    page.move(chip.modelData, page.destination, page.insertion - (adjust ? 1 : 0));
                } else {
                    chip.click();
                }
                page.cancelDrag();
            }
            onCanceled: page.cancelDrag()
        }
    }

    SettingsGroup {
        heading: Tr.t("zones.panelMode")
        icon: "panels"
        RowLayout {
            PageText { Layout.fillWidth: true; text: Tr.t("zones.screens") }
            Repeater {
                model: ["dynamic", "line"]
                ActionButton {
                    required property string modelData
                    objectName: "panelMode-" + modelData
                    Accessible.role: Accessible.RadioButton
                    text: modelData === "line" ? Tr.t("zones.line") : Tr.t("zones.dynamic")
                    selected: (page.link.panelMode ?? "dynamic") === modelData
                    onClicked: page.link.send({v:1, op:"set", key:"panel_mode", value:modelData})
                }
            }
        }
    }
    SettingsGroup {
        heading: Tr.t("common.location")
        icon: "panels"
        OutputPicker {
            id: outputs
            overrides: page.layouts
            onResetOutput: page.save(null)
            onOutputChanged: page.chosen = ""
        }
        RowLayout {
            Item { Layout.fillWidth: true }
            Repeater {
                model: page.presets
                ActionButton {
                    required property var modelData
                    text: modelData.title
                    onClicked: page.save(Panels.expand(modelData.layout, {}))
                }
            }
            ResetButton {
                field: Tr.t("common.location")
                hint: outputs.output === "*" ? Tr.t("zones.standardLayout") : Tr.t("zones.useShared")
                enabled: outputs.individual || (outputs.output === "*" && page.zones.some(zone =>
                    (page.placement[zone] ?? []).join() !== (Panels.expand(page.presets[0].layout, {})[zone] ?? []).join()))
                onClicked: page.save(outputs.output === "*" ? Panels.expand(page.presets[0].layout, {}) : null)
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: Tr.t("zones.dragIconIcon")
        }
        GridLayout {
            columns: page.line ? 5 : 3
            columnSpacing: Tokens.gap
            rowSpacing: Tokens.gap
            uniformCellWidths: true
            Layout.fillWidth: true
            Repeater {
                model: page.zones
                Rectangle {
                    id: slot
                    required property int index
                    required property string modelData
                    readonly property bool active: page.destination === modelData
                    readonly property var names: page.placement[modelData] ?? []
                    Connections {
                        target: page
                        function onLocateDrop(position: point): void {
                            if (slot.contains(slot.mapFromItem(page, position))) {
                                page.destination = slot.modelData;
                                page.insertion = slot.insertAt(position);
                            }
                        }
                    }
                    function insertAt(pointer: point): int {
                        for (let n = 0; n < chips.count; n++) {
                            const chip = chips.itemAt(n);
                            if (chip.mapFromItem(page, pointer).y < chip.height / 2)
                                return n;
                        }
                        return chips.count;
                    }
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitHeight: stack.implicitHeight + 2 * Tokens.gap
                    radius: Tokens.radius
                    color: active ? Tokens.selected : Tokens.surface
                    border.width: active ? 2 : 1
                    border.color: active ? Tokens.accent : Qt.alpha(Tokens.text, 0.09)
                    Behavior on color { ColorAnimation { duration: Tokens.fade } }
                    ColumnLayout {
                        id: stack
                        anchors.fill: parent
                        anchors.margins: Tokens.gap
                        spacing: 4
                        ActionButton {
                            Layout.fillWidth: true
                            implicitHeight: Math.max(28, contentItem.implicitHeight + 6)
                            id: titleButton
                            contentItem: ZoneLabel { button: titleButton }
                            text: page.titles[slot.index]
                            leftPadding: width >= 185 ? 30 : 8
                            Rectangle {
                                visible: titleButton.width >= 185
                                x: 4
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                height: 16
                                radius: 4
                                color: "transparent"
                                border.color: Tokens.divider
                                Rectangle {
                                    x: 3 + (page.line ? slot.index * 3 : slot.index % 3 * 6)
                                    y: page.line || slot.index < 3 ? 3 : 10
                                    width: 6
                                    height: 3
                                    radius: 1.5
                                    color: Tokens.accent
                                }
                            }
                            onClicked: page.move(page.chosen, slot.modelData, -1)
                            background: Rectangle {
                                radius: Tokens.radius
                                color: page.chosen && titleButton.hovered ? Tokens.hover : "transparent"
                                border.width: titleButton.visualFocus ? 1 : 0
                                border.color: Tokens.focusRing
                            }
                        }
                        Repeater {
                            id: chips
                            model: slot.names
                            ModuleButton {
                                id: moduleButton
                                required property int index
                                Layout.fillWidth: true
                                Rectangle {
                                    visible: slot.active && (page.insertion === moduleButton.index || (page.insertion === chips.count && moduleButton.index === chips.count - 1))
                                    width: parent.width
                                    height: 2
                                    y: page.insertion === chips.count ? parent.height + 1 : -3
                                    color: Tokens.accent
                                }
                            }
                        }
                        ActionButton {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            implicitHeight: slot.names.length ? 0 : 32
                            visible: !slot.names.length
                            text: page.chosen ? Tr.t("zones.moveHere") : Tr.t("common.free")
                            enabled: !!page.chosen
                            onClicked: page.move(page.chosen, slot.modelData, -1)
                        }
                        Item { visible: !!slot.names.length; Layout.fillHeight: true; implicitHeight: 0 }
                    }
                }
            }
        }
        Rectangle {
            id: hiddenBox
            z: 1
            ActionButton {
                visible: !!page.dragging
                z: 1
                x: hiddenBox.mapFromItem(page, page.pointer).x - width / 2
                y: hiddenBox.mapFromItem(page, page.pointer).y - height / 2
                text: page.labels[page.dragging] ?? ""
                selected: true
            }
            Layout.fillWidth: true
            implicitHeight: hiddenFlow.implicitHeight + 2 * Tokens.gap
            radius: Tokens.radius
            color: page.destination === "hidden" ? Tokens.selected : Tokens.surface
            Flow {
                id: hiddenFlow
                x: Tokens.gap
                y: Tokens.gap
                width: parent.width - 2 * Tokens.gap
                spacing: Tokens.gap
                PageText { height: 32; text: page.hiddenModules.length ? Tr.t("zones.hidden") : Tr.t("zones.dragHide") }
                Repeater {
                    model: page.hiddenModules
                    ModuleButton {}
                }
            }
        }
        RowLayout {
            PageText {
                Layout.fillWidth: true
                text: page.chosen ? page.labels[page.chosen] : Tr.t("zones.select")
                wrapMode: Text.WordWrap
                color: page.chosen ? Tokens.accent : Tokens.muted
            }
            ActionButton {
                text: Tr.t("zones.moveLeft")
                leadingGlyph: "back"
                enabled: page.position > 0
                onClicked: page.move(page.chosen, page.current, page.position - 1)
            }
            ActionButton {
                text: Tr.t("zones.moveRight")
                trailingGlyph: "next"
                enabled: page.position >= 0 && page.position < page.group.length - 1
                onClicked: page.move(page.chosen, page.current, page.position + 1)
            }
            ActionButton {
                text: Tr.t("common.hide")
                enabled: !!page.current
                onClicked: page.move(page.chosen, "hidden", -1)
            }
        }
    }
    SettingsGroup {
        visible: !page.line
        heading: Tr.t("common.backgroundPanels")
        icon: "palette"
        RowLayout {
            PageText { Layout.fillWidth: true; text: Tr.t("zones.screens") }
            Repeater {
                model: ["capsules", "solid"]
                ActionButton {
                    required property string modelData
                    Accessible.role: Accessible.RadioButton
                    text: modelData === "capsules" ? Tr.t("common.capsules") : Tr.t("zones.solid")
                    selected: page.link.panelStyle === modelData
                    onClicked: page.link.send({v: 1, op: "set", key: "panel_style", value: modelData})
                }
            }
            ResetButton {
                field: Tr.t("common.backgroundPanels")
                hint: Tr.t("common.capsules")
                enabled: page.link.panelStyle !== "capsules"
                onClicked: page.link.send({v: 1, op: "set", key: "panel_style", value: "capsules"})
            }
        }
    }
    OsdSettings { link: page.link }
}

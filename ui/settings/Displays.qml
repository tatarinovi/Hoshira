pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    property CoreLink link: null
    readonly property bool readOnly: link?.umbriel ?? false
    property var wakeSignal: null
    property bool deferredRefresh: false
    property bool backgroundRead: false
    property bool showProfiles: false
    readonly property string primary: link?.preferences.primary_output ?? ""
    readonly property var connectors: Object.keys(outputs).sort()
    property var outputs: ({})
    property var before: ({})
    property var plan: ({})
    property string selected: ""
    property string message: ""
    property bool warning: false
    property int remaining: 0
    readonly property var names: Object.keys(plan).sort()
    readonly property var current: plan[selected] ?? null
    readonly property var mode: current?.mode
    readonly property var original: before[selected] ?? defaultSetting(selected)
    readonly property var modes: outputs[selected]?.modes ?? []
    readonly property var resolutions: modes.map(m => resolution(m)).filter((v,i,a) => a.indexOf(v) === i)
    readonly property var rates: modes.filter(m => resolution(m) === resolution(mode)).map(m => m.refresh_rate).filter((v,i,a) => a.indexOf(v) === i).sort((a,b) => b-a)
    readonly property var rotations: ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"]
    readonly property var rotationLabels: ["0°","90°","180°","270°","Зеркально","Зерк. 90°","Зерк. 180°","Зерк. 270°"]
    readonly property var rects: names.map(n => rect(plan[n]))
    readonly property bool overlap: rects.some((r,i) => rects.some((t,j) => i < j && r.x < t.right && r.right > t.x && r.y < t.bottom && r.bottom > t.y))
    readonly property bool dirty: JSON.stringify(before) !== JSON.stringify(plan)
    spacing: 16

    function resolution(m: var): string {
        return m ? m.width + " × " + m.height : "";
    }
    function hz(value: real): string {
        return (value / 1000).toString().replace(".", ",") + " Гц";
    }
    function rect(s: var): var {
        if (!s) return {x:0, y:0, right:1, bottom:1, w:1, h:1};
        const swap = s.transform.endsWith("90") || s.transform.endsWith("270");
        const w = Math.round((swap ? s.mode.height : s.mode.width) / s.scale);
        const h = Math.round((swap ? s.mode.width : s.mode.height) / s.scale);
        return {x:s.x, y:s.y, right:s.x+w, bottom:s.y+h, w, h};
    }
    function patch(values: var): void {
        const next = Object.assign({}, plan);
        next[selected] = Object.assign({}, current, values);
        plan = next;
        message = "";
    }
    function defaultSetting(name: string): var {
        const modes = outputs[name]?.modes ?? [];
        if (!modes.length)
            return null;
        return {mode:modes[0], vrr:false, scale:1, transform:"normal", x:0, y:0};
    }
    function switchOutput(on: bool): void {
        if (on) {
            const next = Object.assign({}, plan);
            next[selected] = before[selected] ?? Object.assign({}, original, {x:Math.max(0,...rects.map(r => r.right)), y:0});
            plan = next;
        } else if (names.length > 1) {
            const next = Object.assign({}, plan);
            delete next[selected];
            plan = next;
        }
        message = "";
    }
    function arrange(): void {
        const next = {};
        let x = 0;
        for (const n of names.slice().sort((a,b) => plan[a].x - plan[b].x)) {
            next[n] = Object.assign({}, plan[n], {x, y:0});
            x += rect(plan[n]).w;
        }
        plan = next;
        message = "";
    }
    function dropAt(dx: real, dy: real): void {
        const old = rect(current);
        let x = Math.round(old.x + dx);
        let y = Math.round(old.y + dy);
        const snap = 10 / canvas.factor;
        for (const n of names) {
            if (n === selected)
                continue;
            const r = rect(plan[n]);
            for (const edge of [r.x, r.right - old.w, r.right, r.x - old.w])
                if (Math.abs(x - edge) < snap) x = edge;
            for (const edge of [r.y, r.bottom - old.h, r.bottom, r.y - old.h])
                if (Math.abs(y - edge) < snap) y = edge;
        }
        patch({x,y});
    }
    function refresh(automatic: bool): void {
        if (job.running) {
            deferredRefresh = true;
            return;
        }
        backgroundRead = automatic;
        if (!automatic) message = "";
        job.command = [executable, "displays", "list"];
        job.running = true;
    }
    function preview(): void {
        if (readOnly) return;
        message = "";
        backgroundRead = false;
        job.command = [executable, "displays", "preview", JSON.stringify({before, next:plan})];
        job.running = true;
    }
    function respond(keep: bool): void {
        remaining = 0;
        job.write(keep ? "confirm\n" : "cancel\n");
    }
    function receive(data: string): void {
        const reply = JSON.parse(data);
        if (!reply.ok || !backgroundRead) warning = !reply.ok;
        if (!reply.ok) {
            remaining = 0;
            message = reply.error.message;
        } else if (reply.event === "preview") {
            remaining = reply.seconds;
        } else if (reply.outputs) {
            const changed = JSON.stringify(reply.plan) !== JSON.stringify(before)
                || JSON.stringify(reply.outputs) !== JSON.stringify(outputs);
            if (backgroundRead && !changed)
                return;
            if (backgroundRead && dirty) {
                warning = true;
                message = "Конфигурация экранов изменилась. Черновик сброшен.";
            }
            outputs = reply.outputs;
            plan = reply.plan;
            before = reply.plan;
            if (!connectors.includes(selected))
                selected = names.includes(primary) ? primary : names[0] ?? connectors[0] ?? "";
            if (!selected)
                message = "Нет активных экранов.";
        } else {
            remaining = 0;
            if (reply.saved) before = plan;
            else plan = before;
            message = reply.saved ? "Изменения сохранены" : "Прежняя конфигурация восстановлена";
        }
    }
    function wake(): void {
        if (remaining > 0) respond(false);
        settle.restart();
    }
    Component.onCompleted: {
        refresh(false);
        // Plasma is optional. Its D-Bus types must not become an import dependency.
        const type = Qt.createComponent("org.kde.plasma.workspace.dbus", "SignalWatcher");
        if (type.status === Component.Ready) {
            wakeSignal = Qt.createQmlObject(`
                import org.kde.plasma.workspace.dbus
                SignalWatcher {
                    busType: BusType.System
                    service: "org.freedesktop.login1"
                    path: "/org/freedesktop/login1"
                    iface: "org.freedesktop.login1.Manager"
                    signal sleeping(bool entering)
                    function dbusPrepareForSleep(entering) { sleeping(entering) }
                }`, page, "MonitorWake");
            wakeSignal.sleeping.connect(entering => {
                if (entering && page.remaining > 0) page.respond(false);
                if (!entering) page.wake();
            });
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged(): void { settle.restart(); }
    }
    Connections {
        target: page.Window.window
        function onActiveChanged(): void {
            if (page.Window.window?.active) settle.restart();
        }
    }
    Timer { id: settle; interval: 450; onTriggered: page.refresh(true) }
    DisplayNumbers { id: badges; connectors: page.connectors }
    Process {
        id: job
        stdinEnabled: true
        stdout: SplitParser {
            onRead: data => page.receive(data)
        }
        onExited: (code, status) => {
            page.remaining = 0;
            if (page.deferredRefresh) {
                page.deferredRefresh = false;
                settle.restart();
            }
            if (code !== 0 && !page.message) {
                page.warning = true;
                page.message = "Не удалось получить ответ от Hoshira. Обновите список экранов.";
            }
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: page.remaining > 0
        onTriggered: page.remaining--
    }
    SettingsGroup {
        heading: "Расположение"
        icon: "monitor"
        description: page.readOnly
            ? "Здесь можно выбрать основной экран Hoshira. Остальные параметры задаются в config.toml Umbriel."
            : ""
        Rectangle {
            id: canvas
            Popup {
                parent: Overlay.overlay
                anchors.centerIn: parent
                modal: true
                focus: true
                closePolicy: Popup.NoAutoClose
                visible: page.remaining > 0
                padding: 20
                width: Math.min(390, parent?.width ?? 390)
                background: PopupSurface {}
                Overlay.modal: Rectangle {color:Tokens.scrim}
                contentItem: ColumnLayout {
                    spacing: 16
                    Keys.onEscapePressed: page.respond(false)
                    PageText {
                        Layout.fillWidth: true
                        text: "Сохранить настройки экранов?"
                        heading: true
                        wrapMode: Text.Wrap
                    }
                    PageText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: "Через " + page.remaining + " с вернётся прежний режим."
                    }
                    RowLayout {
                        ActionButton {
                            Layout.fillWidth: true
                            text: "Вернуть"
                            onClicked: page.respond(false)
                        }
                        ActionButton {
                            Layout.fillWidth: true
                            text: "Сохранить"
                            selected: true
                            onClicked: page.respond(true)
                        }
                    }
                }
            }
            Layout.fillWidth: true
            visible: page.names.length > 0
            implicitHeight: page.names.length > 1 ? 192 : 144
            color: Tokens.surface
            radius: Tokens.radius
            clip: true
            readonly property real leftEdge: page.names.length ? Math.min(...page.rects.map(r => r.x)) : 0
            readonly property real topEdge: page.names.length ? Math.min(...page.rects.map(r => r.y)) : 0
            readonly property real wide: page.names.length ? Math.max(...page.rects.map(r => r.right)) - leftEdge : 1
            readonly property real tall: page.names.length ? Math.max(...page.rects.map(r => r.bottom)) - topEdge : 1
            readonly property real factor: Math.max(0.0001, Math.min((width-32)/wide, (height-32)/tall))
            Repeater {
                model: page.names
                Rectangle {
                    id: monitor
                    required property string modelData
                    required property int index
                    readonly property var box: page.rects[index] ?? page.rect(null)
                    readonly property bool chosen: page.selected === modelData
                    x: (canvas.width - canvas.wide * canvas.factor)/2 + (box.x-canvas.leftEdge)*canvas.factor + drag.translation.x + 2
                    y: (canvas.height - canvas.tall * canvas.factor)/2 + (box.y-canvas.topEdge)*canvas.factor + drag.translation.y + 2
                    width: Math.max(4,box.w*canvas.factor - 4)
                    height: Math.max(4,box.h*canvas.factor - 4)
                    radius: Math.min(Tokens.radius,width/4,height/4)
                    border.color: page.overlap ? Tokens.warning : chosen ? Tokens.accent : Tokens.divider
                    color: chosen ? Tokens.panelSelection : drag.containsMouse ? Tokens.hover : Tokens.surface
                    z: chosen ? 1 : 0
                    clip: true
                    Column {
                        anchors.centerIn: parent
                        width: Math.max(0,parent.width-12)
                        spacing: 4
                        PageText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Tokens.numberFont
                            font.pixelSize: 24
                            color: monitor.chosen ? Tokens.accent : Tokens.text
                            text: page.connectors.indexOf(monitor.modelData) + 1
                        }
                        PageText {
                            visible: monitor.height > 60
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: monitor.modelData + (monitor.modelData === page.primary ? "  ·  Основной" : "")
                        }
                        PageText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: monitor.height > 89
                            text: page.resolution(page.plan[monitor.modelData]?.mode)
                        }
                    }
                    MouseArea {
                        id: drag
                        hoverEnabled: true
                        enabled: !job.running
                        property point start
                        property point translation
                        anchors.fill: parent
                        preventStealing: true
                        cursorShape: page.readOnly ? Qt.PointingHandCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: mouse => {
                            page.selected = monitor.modelData;
                            start = mapToItem(canvas, mouse.x, mouse.y);
                        }
                        onPositionChanged: mouse => {
                            if (pressed && !page.readOnly) {
                                const pos = mapToItem(canvas, mouse.x, mouse.y);
                                translation = Qt.point(pos.x-start.x,pos.y-start.y);
                            }
                        }
                        onReleased: {
                            if (!page.readOnly && Math.hypot(translation.x,translation.y) > 3)
                                page.dropAt(translation.x/canvas.factor, translation.y/canvas.factor);
                            translation = Qt.point(0,0);
                        }
                        onCanceled: translation = Qt.point(0,0)
                    }
                }
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            ActionButton {
                text: "Показать номера"
                Accessible.name: "Показать номера экранов"
                enabled: !job.running && page.names.length > 0
                onClicked: badges.identify()
            }
            ActionButton {
                visible: !page.readOnly
                text: "Профили"
                selected: page.showProfiles
                enabled: !job.running
                onClicked: page.showProfiles = !page.showProfiles
            }
            ActionButton {
                text: "В ряд"
                visible: !page.readOnly && page.names.length > 1
                enabled: !job.running
                onClicked: page.arrange()
            }
            ActionButton {
                text: "Обновить"
                enabled: !job.running
                onClicked: page.refresh(false)
            }
        }
        DisplayProfiles {
            visible: !page.readOnly && page.showProfiles
            enabled: !job.running
            Layout.fillWidth: true
            executable: page.executable
            plan: page.plan
            outputs: page.outputs
            valid: !page.overlap && page.names.length > 0
            onLoaded: draft => {
                page.plan = draft;
                page.showProfiles = false;
                page.warning = false;
                page.message = "Профиль загружен. Проверьте расположение.";
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !page.readOnly && page.names.length > 1
            color: page.overlap ? Tokens.warning : Tokens.muted
            text: page.overlap ? "Экраны перекрываются. Раздвиньте их или нажмите «В ряд»." : "Перетащите экраны в нужное положение. Края притягиваются."
            wrapMode: Text.Wrap
        }
    }

    component Choice: ComboBox {
        id: picker
        implicitHeight: 40
        implicitWidth: 144
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        leftPadding: 12
        rightPadding: 28
        font.family: Tokens.numberFont
        font.pixelSize: Tokens.body
        contentItem: PageText { text: picker.displayText; font: picker.font; color: Tokens.text }
        indicator: Glyph { kind: "down"; size: 18; ink: Tokens.muted; x: picker.width - 22; anchors.verticalCenter: parent.verticalCenter }
        background: Rectangle {
            radius: Tokens.radius
            color: picker.hovered ? Tokens.hover : Tokens.surface
            border.color: picker.visualFocus ? Tokens.accent : "transparent"
        }
        delegate: ItemDelegate {
            id: option
            required property string modelData
            required property int index
            width: picker.width - 8
            height: 36
            contentItem: PageText { text: option.modelData; font: picker.font; color: Tokens.text }
            background: Rectangle {
                radius: Tokens.gap
                color: option.index === picker.highlightedIndex ? Tokens.panelSelection : "transparent"
            }
        }
        popup: Popup {
            y: picker.height + 4
            width: picker.width
            implicitHeight: Math.min(224, rows.contentHeight + 8)
            padding: 4
            margins: 8
            contentItem: ListView {
                id: rows
                clip: true
                model: picker.delegateModel
                currentIndex: picker.highlightedIndex
                ScrollBar.vertical: ScrollBar {}
            }
            background: PopupSurface {}
            enter:Transition {NumberAnimation {property:"opacity";from:0;to:1;duration:Tokens.fade}}
        }
    }
    SettingsGroup {
        heading: page.outputs[page.selected]?.model || page.selected || "Выбор экрана"
        icon: "settings"
        visible: !!page.connectors.length || !!page.primary
        Flow {
            Layout.fillWidth: true
            visible: page.connectors.length > 1 || !page.current
            spacing: 8
            Repeater {
                model: page.connectors
                ActionButton {
                    required property string modelData
                    required property int index
                    text: (index + 1) + " · " + modelData + (page.plan[modelData] ? "" : " · Выкл.")
                    selected: page.selected === modelData
                    enabled: !job.running
                    onClicked: page.selected = modelData
                }
            }
        }
        PageText {
            visible: page.readOnly && !!page.selected
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: [page.selected, page.current && page.outputs[page.selected]?.powered === false ? "Экран погашен" : ""].filter(Boolean).join(" · ")
        }
        PageText {
            visible: page.readOnly && !!page.current
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: !visible || !page.current ? "" : "Разрешение " + page.resolution(page.mode)
                + "  ·  Частота " + page.hz(page.mode.refresh_rate)
                + "  ·  Масштаб " + Math.round(page.current.scale * 100) + " %"
                + "\nПоворот " + page.rotationLabels[page.rotations.indexOf(page.current.transform)]
                + "  ·  X " + page.current.x + "  ·  Y " + page.current.y
                + "  ·  VRR " + (!page.outputs[page.selected]?.vrr_supported ? "нет данных" : page.current.vrr ? "вкл." : "выкл.")
        }
        SettingToggle {
            visible: !page.readOnly && (page.connectors.length > 1 || !page.current)
            enabled: !job.running && (page.current ? page.names.length > 1 : !!page.original)
            text: page.names.length === 1 && page.current ? "Последний активный экран" : "Использовать экран"
            current: !!page.current
            resetValue: !!page.before[page.selected]
            resetHint: "Состояние до редактирования"
            onEdited: state => page.switchOutput(state)
        }
        ColumnLayout {
            visible: !page.readOnly && !!page.current
            enabled: !job.running
            Layout.fillWidth: true
            spacing: 8
            component Coordinate: Field {
                id: input
                required property string axis
                Layout.preferredWidth: 92
                font.family: Tokens.numberFont
                Accessible.name: "Координата " + axis
                validator: IntValidator { bottom: -100000; top: 100000 }
                text: String(page.current?.[axis] ?? 0)
                onEditingFinished: {
                    const change = {};
                    change[axis] = Number(text);
                    page.patch(change);
                }
            }
            component ChoiceHeader: RowLayout {
                id: header
                required property string title
                required property bool changed
                property string hint: "Текущее значение монитора"
                signal reset()
                Layout.fillWidth: true
                PageText { text: header.title; color: Tokens.text; Layout.fillWidth: true }
                ResetButton {
                    field: header.title
                    hint: header.hint
                    enabled: header.changed
                    onClicked: header.reset()
                }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: width > 680 ? 4 : 2
                columnSpacing: 8
                rowSpacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    ChoiceHeader {
                        title: "Разрешение"
                        hint: "Вернуть разрешение монитора и совместимую частоту"
                        changed: page.resolution(page.mode) !== page.resolution(page.original?.mode)
                        onReset: page.patch({mode: page.modes.find(m => page.resolution(m) === page.resolution(page.original.mode) && m.refresh_rate === page.mode.refresh_rate) ?? page.original.mode})
                    }
                    Choice {
                        Accessible.name: "Разрешение"
                        model: page.resolutions
                        currentIndex: page.resolutions.indexOf(page.resolution(page.mode))
                        onActivated: index => {
                            const options = page.modes.filter(m => page.resolution(m) === page.resolutions[index]);
                            page.patch({mode: options.find(m => m.refresh_rate === page.mode.refresh_rate) ?? options[0]});
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    ChoiceHeader {
                        title: "Частота"
                        hint: "Вернуть частоту монитора и совместимое разрешение"
                        changed: page.mode?.refresh_rate !== page.original?.mode.refresh_rate
                        onReset: page.patch({mode: page.modes.find(m => page.resolution(m) === page.resolution(page.mode) && m.refresh_rate === page.original.mode.refresh_rate) ?? page.original.mode})
                    }
                    Choice {
                        Accessible.name: "Частота обновления"
                        model: page.rates.map(v => page.hz(v))
                        currentIndex: page.rates.indexOf(page.mode?.refresh_rate)
                        onActivated: index => page.patch({mode: page.modes.find(m => m.refresh_rate === page.rates[index] && page.resolution(m) === page.resolution(page.mode))})
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    ChoiceHeader {
                        title: "Масштаб"
                        changed: page.current?.scale !== page.original?.scale
                        onReset: page.patch({scale: page.original.scale})
                    }
                    Choice {
                        id: scales
                        Accessible.name: "Масштаб"
                        readonly property var values: [0.75,1,1.25,1.5,1.75,2,2.5,3,4,page.current?.scale ?? 1].filter((v,i,a) => a.indexOf(v) === i).sort((a,b) => a-b)
                        model: values.map(v => Math.round(v*10000)/100 + " %")
                        currentIndex: values.indexOf(page.current?.scale)
                        onActivated: index => page.patch({scale: values[index]})
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    ChoiceHeader {
                        title: "Поворот"
                        changed: page.current?.transform !== page.original?.transform
                        onReset: page.patch({transform: page.original.transform})
                    }
                    Choice {
                        Accessible.name: "Поворот против часовой стрелки"
                        model: page.rotationLabels
                        currentIndex: page.rotations.indexOf(page.current?.transform)
                        onActivated: index => page.patch({transform: page.rotations[index]})
                    }
                }
            }
            RowLayout {
                visible: page.names.length > 1
                spacing: 8
                PageText { text: "Координаты"; Layout.fillWidth: true; color: Tokens.text }
                PageText { text: "X" }
                Coordinate { axis: "x" }
                ResetButton {
                    field: "Координата X"
                    hint: "Как сейчас · " + (page.original?.x ?? 0)
                    enabled: page.current?.x !== page.original?.x
                    onClicked: page.patch({x: page.original.x})
                }
                PageText { text: "Y" }
                Coordinate { axis: "y" }
                ResetButton {
                    field: "Координата Y"
                    hint: "Как сейчас · " + (page.original?.y ?? 0)
                    enabled: page.current?.y !== page.original?.y
                    onClicked: page.patch({y: page.original.y})
                }
            }
        }
        SettingToggle {
            visible: !!page.link && (!page.readOnly || !!page.selected) && (!!page.before[page.selected] || page.primary === page.selected)
            enabled: !!page.link?.ready && !job.running
            text: "Основной для Hoshira · применяется сразу"
            current: !!page.primary && page.primary === page.selected
            onEdited: state => page.link.setOption("primary_output", state ? page.selected : "")
        }
        ActionButton {
            visible: !!page.primary && !page.connectors.includes(page.primary)
            text: "Забыть отключённый основной экран " + page.primary
            onClicked: page.link.setOption("primary_output", "")
        }
        SettingToggle {
            visible: !page.readOnly && !!page.current
            enabled: !!page.outputs[page.selected]?.vrr_supported && !job.running
            opacity: enabled ? 1 : 0.55
            text: page.outputs[page.selected]?.vrr_supported ? "Переменная частота обновления (VRR)" : "VRR недоступна на этом экране"
            current: !!page.current?.vrr
            resetValue: !!page.original?.vrr
            resetHint: "Текущий режим VRR"
            onEdited: state => page.patch({vrr: state})
        }
    }
    PageText {
        visible: !!page.message
        Layout.fillWidth: true
        wrapMode: Text.WrapAnywhere
        text: page.message
        color: page.warning ? Tokens.warning : Tokens.accent
    }
    RowLayout {
        visible: !page.readOnly
        Layout.fillWidth: true
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "На подтверждение режима будет 20 секунд"
        }
        ActionButton {
            visible: page.dirty
            text: "Сбросить"
            enabled: page.dirty && !job.running
            onClicked: { page.plan = page.before; page.message = ""; }
        }
        ActionButton {
            selected: true
            text: "Попробовать"
            enabled: page.dirty && !page.overlap && !job.running
            onClicked: page.preview()
        }
    }
}

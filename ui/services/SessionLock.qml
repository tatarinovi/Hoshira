pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import "../auth"
import "../design"
import "KeyboardLayouts.js" as Layouts

Scope {
    id: root
    required property CoreLink link
    readonly property bool locking: guard.locked
    readonly property bool secured: guard.locked && guard.secure
    readonly property bool accepting: secured && pam.active && pam.responseRequired && !pam.responseVisible && !submitted
    property bool submitted: false
    property bool unsupportedPrompt: false
    property string problem: ""
    property var loginWatcher: null
    signal resetForms()

    // Keep the choice independent of pointer position and active workspace.
    readonly property var promptScreen: Quickshell.screens.find(s => s.name === root.link.preferences.primary_output)
        ?? Quickshell.screens[0] ?? null
    // During hotplug Qt can briefly associate two surfaces with the same output.
    property var forms: []
    readonly property AuthView prompt: forms.find(f => f && f.enabled) ?? null

    function request(): void {
        if (!guard.locked) {
            problem = "";
            guard.locked = true;
        }
    }
    function begin(): void {
        if (!secured || pam.active) return;
        submitted = false;
        unsupportedPrompt = false;
        if (!pam.start()) problem = Tr.t("sessionLock.serviceUnavailable");
    }
    onSecuredChanged: {
        if (secured) Qt.callLater(begin);
        else {
            retry.stop();
            submitted = false;
            if (pam.active) pam.abort();
        }
    }
    Connections {
        target: root.link
        function onLockRequested(): void { root.request(); }
    }
    IpcHandler {
        target: "session"
        function lock(): void { root.request(); }
    }
    Timer { id: retry; interval: 650; onTriggered: root.begin() }
    PamContext {
        id: pam
        // Leave user unset: PAM must authenticate the owner of the process.
        config: "system-local-login"
        onPamMessage: {
            if (responseRequired && !responseVisible) {
                root.submitted = false;
                root.resetForms();
            } else if (responseRequired) {
                root.unsupportedPrompt = true;
                root.problem = Tr.t("sessionLock.screenLockSupportsLogin");
                abort();
            }
        }
        onError: if (!root.unsupportedPrompt) root.problem = Tr.t("sessionLock.serviceUnavailable")
        onCompleted: result => {
            if (!root.secured || root.unsupportedPrompt) return;
            if (root.submitted && result === PamResult.Success) {
                root.submitted = false;
                guard.locked = false;
                return;
            }
            root.problem = result === PamResult.Failed ? Tr.t("sessionLock.checkPassword") : Tr.t("sessionLock.failedConfirmInput");
            if (root.submitted) retry.restart();
            root.submitted = false;
        }
    }
    WlSessionLock {
        id: guard
        WlSessionLockSurface {
            id: surface
            color: Tokens.tint
            readonly property var output: screen
            readonly property string path: root.link.wallpapers[output?.name ?? ""] ?? root.link.wallpapers["*"] ?? ""
            readonly property bool primary: !!output && output === root.promptScreen
            readonly property url backgroundUrl: path ? "file://" + path.split("/").map(s => encodeURIComponent(s)).join("/") : Qt.resolvedUrl("../assets/dusk.png")

            // All outputs keep a lock surface. Only the selected one owns a password field.
            Image {
                id: backdrop
                anchors.fill: parent
                visible: !surface.primary
                focus: visible
                source: visible ? surface.backgroundUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(Math.max(1, width), Math.max(1, height))
                asynchronous: true
                cache: false
                Rectangle { anchors.fill: parent; color: "#7808101e" }

                // The compositor may give keyboard focus to another lock surface.
                function routeKeys(): void {
                    if (visible && root.secured && root.prompt)
                        root.prompt.forwardKeysFrom(backdrop);
                    else Keys.forwardTo = [];
                }
                onVisibleChanged: routeKeys()
                Component.onCompleted: routeKeys()
                Connections {
                    target: root
                    function onPromptChanged(): void { backdrop.routeKeys(); }
                    function onSecuredChanged(): void { backdrop.routeKeys(); }
                }
            }
            Loader {
                anchors.fill: parent
                active: surface.primary
                focus: active
                sourceComponent: AuthView {
                    id: form
                    enabled: surface.primary
                    Component.onCompleted: {
                        root.forms = root.forms.concat([form]);
                        reset();
                    }
                    Component.onDestruction: root.forms = root.forms.filter(f => f && f !== form)
                    uiFamily: Tokens.uiFont
                    numberFamily: Tokens.numberFont
                    username: root.link.account.username
                    avatar: root.link.account.avatar
                    wallpaper: surface.backgroundUrl
                    accent: Tokens.accent
                    materialStyle: Tokens.expressive
                    fieldInk: Tokens.expressive ? Tokens.text : "white"
                    tint: Tokens.expressive ? Tokens.surfaceHigh : Tokens.tint
                    readonly property bool canRetry: root.secured && !!root.problem && !pam.active && !retry.running
                    statusText: canRetry ? root.problem + Tr.t("sessionLock.enterScreenRetry") : root.problem
                    TapHandler {
                        enabled: form.canRetry
                        onTapped: root.begin()
                    }
                    Keys.onPressed: event => {
                        if (canRetry && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                            event.accepted = true;
                            root.begin();
                        }
                    }
                    busy: root.submitted
                    canSubmit: surface.primary && root.accepting
                    layoutLabel: (root.link.desktop?.keyboard ?? "").slice(0, 2).toUpperCase()
                    onSwitchLayout: {
                        if (root.secured) Layouts.choose(root.link, Layouts.nextIndex(root.link.desktop));
                    }
                    onSubmitted: password => {
                        if (!surface.primary || !root.accepting || !password) return;
                        root.submitted = true;
                        root.problem = "";
                        root.resetForms();
                        pam.respond(password);
                    }
                    Connections {
                        target: root
                        function onResetForms(): void { form.reset(); }
                    }
                }
            }
        }
    }

    // logind escapes the initial digit of numeric session ids (10 -> _310).
    function watch(id: string): void {
        if (!/^[a-zA-Z0-9]+$/.test(id)) return;
        const type = Qt.createComponent("org.kde.plasma.workspace.dbus", "SignalWatcher");
        if (type.status !== Component.Ready) return;
        const key = id.replace(/^[0-9]/, digit => "_3" + digit);
        loginWatcher = Qt.createQmlObject(`
            import org.kde.plasma.workspace.dbus
            SignalWatcher {
                busType: BusType.System
                service: "org.freedesktop.login1"
                path: "/org/freedesktop/login1/session/${key}"
                iface: "org.freedesktop.login1.Session"
                signal requested()
                function dbusLock() { requested(); }
            }`, root, "SessionLockSignal");
        loginWatcher.requested.connect(root.request);
    }
    Component.onCompleted: {
        const session = Quickshell.env("XDG_SESSION_ID");
        if (session) watch(session);
        else lookup.running = true;
        if (secured) Qt.callLater(begin);
    }
    Process {
        id: lookup
        command: ["loginctl", "show-user", "--property=Display", "--value"]
        stdout: StdioCollector { onStreamFinished: root.watch(text.trim()) }
    }
}

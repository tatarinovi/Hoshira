pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "layout"
import "design"
import "services"
import "settings"

ShellRoot {
    id: root
    CoreLink { id: core }
    readonly property NaomiChat chat: core.naomiChat
    Binding { target: root.chat; property: "onDesktop"; value: surface.visible }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    NaomiOverlay {
        id: surface
        chat: root.chat
        preferences: core.preferences
        paused: !core.ready || core.conceals("naomi", pinned)
    }
    NaomiDialogue { id: dialogue; chat: root.chat; display: surface.output; figure: surface.figure }
    NaomiHistory { id: history; chat: root.chat }
    Process { id: capture }
    Timer {
        running: true
        interval: 500
        onTriggered: {
            try { test.runAll(); console.log("NAOMI_INTERACTION_PASS"); Qt.quit(); }
            catch (error) { console.error(error, error.stack); Qt.exit(1); }
        }
    }
    TestCase {
        id: test
        when: false
        function shot(name) {
            const dir = Quickshell.env("SORAE_TEST_SHOTS");
            if (!dir) return;
            wait(180);
            capture.command = ["niri", "msg", "action", "screenshot-screen", "--show-pointer", "false", "--path", dir + "/" + name + ".png"];
            capture.running = true;
            tryVerify(() => !capture.running);
            wait(100);
        }
        function runAll() {
            const chat = root.chat;
            tryVerify(() => core.ready && surface.visible && surface.actor?.ready);
            verify(surface.implicitHeight > surface.sh * 0.4);
            const actor = surface.actor, x = actor.width / 2, y = actor.height * 0.12;
            mousePress(actor,x,y);
            mouseMove(actor,x-20,y+20,20,Qt.LeftButton);
            mouseRelease(actor,x-20,y+20);
            compare(chat.view,"");
            mousePress(actor,x,y,Qt.RightButton);
            mouseMove(actor,x-22,y,20,Qt.RightButton);
            mouseRelease(actor,x-22,y,Qt.RightButton);
            compare(chat.view,"");
            wait(450);
            mouseClick(actor,x,y,Qt.RightButton);
            tryVerify(() => chat.view === "menu" && dialogue.visible && chat.loaded);
            shot("menu");
            chat.close();
            mouseClick(actor,x,y);
            tryVerify(() => chat.view === "quick" && dialogue.visible);
            const input = findChild(dialogue.contentItem,"naomi-input");
            tryVerify(() => input && input.activeFocus);
            core.ai.run("models");
            tryVerify(() => core.ai.models.length === 2);
            compare(core.ai.thinking.local,"toggle");
            input.insert(0, "Привет, Наоми!");
            tryVerify(() => chat.draft === input.text);
            keyClick(Qt.Key_Return,Qt.ShiftModifier);
            tryVerify(() => chat.draft.includes("\n"));
            chat.edit("Привет, Наоми!");
            keyClick(Qt.Key_Return);
            tryVerify(() => chat.busy && !!chat.live);
            chat.edit("Черновик…");
            chat.show("history");
            tryVerify(() => history.visible && !dialogue.visible && chat.messages.count === 2);
            tryVerify(() => !chat.busy && chat.tail.status === "ok");
            compare(chat.draft,"Черновик…");
            compare(chat.messages.count,2);
            tryVerify(() => findChild(history.contentItem,"naomi-message-0")?.body === "Привет, Наоми!");
            tryVerify(() => findChild(history.contentItem,"naomi-message-1")?.body === chat.tail.text);
            shot("history");
            chat.show("quick");
            tryVerify(() => !history.visible && dialogue.visible && input.text === chat.draft);
            chat.edit("Расскажи про звёзды");
            chat.send();
            tryVerify(() => chat.busy && !!chat.live);
            chat.stop();
            tryVerify(() => chat.retryable);
            chat.send(true);
            tryVerify(() => !chat.busy && chat.tail.status === "ok");
            compare(chat.latest.length,4);
            tryVerify(() => dialogue.mask.regions.length === 6);
            const quick = findChild(dialogue.contentItem,"naomi-quick");
            verify(quick.x >= 0 && quick.x + quick.width < surface.figure.x);
            verify(quick.y >= 0 && quick.y + quick.height <= dialogue.height);
            shot("quick");
            core.sharing = true;
            tryVerify(() => !dialogue.visible && !surface.visible);
            chat.show("history");
            verify(!history.visible);
            core.sharing = false;
            chat.show("history");
            tryVerify(() => history.visible);
            chat.query = "ПРИВЕТ";
            chat.page(false);
            tryVerify(() => !chat.paging && chat.messages.count === 3);
            chat.secured = true;
            tryVerify(() => !history.visible && !dialogue.visible);
            chat.secured = false;
            chat.hide(-1);
            tryVerify(() => !surface.visible && surface.hidden);
            core.setOption("naomi_hidden_until", Math.floor(Date.now()/1000)+2);
            tryVerify(() => surface.visible && !surface.hidden);
            chat.hide(900);
            tryVerify(() => surface.hidden);
            chat.restore();
            tryVerify(() => !surface.hidden);
            chat.clear();
            tryVerify(() => !chat.latest.length);
        }
    }
}

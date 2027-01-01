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
    Binding { target: root.chat; property: "canReact"; value: !!surface.actor?.ready && !surface.actor.software }
    Binding { target: root.chat; property: "onDesktop"; value: surface.visible }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    NaomiOverlay {
        id: surface
        quiet: false
        chat: root.chat
        preferences: core.preferences
        paused: !core.ready || core.conceals("naomi", pinned)
    }
    NaomiDialogue { id: dialogue; chat: root.chat; display: surface.visual; headBounds: surface.headBounds }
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
            const dir = Quickshell.env("HOSHIRA_TEST_SHOTS");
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
            const grip = findChild(surface.contentItem,"naomi-carry");
            mousePress(actor,x,y);
            mouseMove(actor,x-20,y+20,20,Qt.LeftButton);
            const notice = chat.aside.text;
            verify(!!notice && !chat.aside.cooldown.running);
            mouseMove(actor,x-25,y+20,20,Qt.LeftButton);
            compare(chat.aside.text,notice);
            mouseRelease(actor,x-25,y+20);
            tryVerify(() => !grip.busy);
            compare(chat.view,"");
            verify(!surface.touching);
            mousePress(actor,x,y,Qt.RightButton);
            mouseMove(actor,x-22,y,20,Qt.RightButton);
            mouseRelease(actor,x-22,y,Qt.RightButton);
            compare(chat.view,"");
            tryVerify(() => !grip.busy);
            mouseClick(actor,x,y,Qt.RightButton);
            tryVerify(() => chat.view === "menu" && dialogue.visible && chat.loaded);
            // The Wayland surface can be visible before it has keyboard focus.
            tryVerify(() => dialogue.contentItem.Window.active);
            const radial = findChild(dialogue.contentItem, "naomi-menu");
            tryCompare(radial, "reveal", 1);
            verify(Math.abs(radial.x + radial.width + 6 - surface.headBounds.x) < 1);
            shot("menu");
            function scrollTimer(item, delta) {
                const root = dialogue.contentItem;
                const pos = item.mapToItem(root, item.width/2, item.height/2);
                mouseMove(root, pos.x, pos.y);
                mouseWheel(root, pos.x, pos.y, 0, delta);
            }
            const hideButton = findChild(radial, "naomi-option-3");
            const prev = findChild(radial, "naomi-hide-prev");
            const next = findChild(radial, "naomi-hide-next");
            compare(hideButton.text, "Спрятать на час");
            mouseClick(next, next.width/2, next.height/2);
            compare(hideButton.text, "Спрятать на 5 минут");
            scrollTimer(hideButton, 120);
            tryCompare(hideButton, "text", "Спрятать на 10 минут");
            scrollTimer(next, 120);
            tryCompare(hideButton, "text", "Спрятать на 30 минут");
            scrollTimer(hideButton, -120);
            tryCompare(radial, "minutes", 10);
            mouseClick(prev, prev.width/2, prev.height/2);
            compare(radial.minutes, 5);
            compare(chat.view, "menu");
            verify(!surface.hidden);
            const more = findChild(radial, "naomi-more");
            const star = findChild(more, "naomi-star");
            mouseMove(more, more.width/2, more.height/2);
            tryVerify(() => more.hovered);
            tryCompare(star, "rotation", Tokens.reducedMotion ? 0 : 24);
            shot("star");
            Tokens.gamePauseMotion = true;
            tryCompare(star, "rotation", 0);
            mouseMove(more, -12, -12);
            more.forceActiveFocus(Qt.TabFocusReason);
            tryVerify(() => more.visualFocus);
            compare(star.rotation, 0);
            Tokens.gamePauseMotion = false;
            tryCompare(star, "rotation", Tokens.reducedMotion ? 0 : 24);
            mouseClick(more, more.width/2, more.height/2);
            tryVerify(() => radial.more);
            keyClick(Qt.Key_Escape);
            compare(chat.view, "");
            verify(!chat.floating);
            if (Tokens.menuFade > 0 && dialogue.closing)
                compare(dialogue.mask, dialogue.emptyHit);
            tryVerify(() => !dialogue.visible);
            compare(radial.reveal, 0);
            mousePress(actor,x,y);
            wait(grip.pressAndHoldInterval + 150);
            mouseRelease(actor,x,y);
            verify(!surface.touching);
            compare(chat.view, "");
            mouseClick(actor,x,y);
            verify(surface.touching);
            compare(chat.view, "");
            compare(actor.stroke.energy, 0);
            tryVerify(() => !surface.touching);
            mouseClick(actor,x,y,Qt.RightButton);
            tryVerify(() => chat.view === "menu" && dialogue.contentItem.Window.active);
            mouseClick(findChild(dialogue.contentItem,"naomi-option-0"),48,25);
            tryVerify(() => chat.view === "quick" && dialogue.visible);
            const input = findChild(dialogue.contentItem,"naomi-input");
            tryVerify(() => input && input.activeFocus);
            core.ai.run("models");
            tryVerify(() => core.ai.models.length === 2);
            compare(core.ai.thinking.local,"toggle");
            compare(core.ai.status, "Список моделей обновлён");
            core.ai.run("check");
            tryCompare(core.ai, "status", core.ai.models.includes(core.ai.modelId) ? "Сервер доступен. Модель есть в списке"
                : "Сервер доступен. Указанной модели нет в списке");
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
            chat.close();
            chat.aside.offer("carry.started");
            compare(chat.aside.text,"");
            chat.show("quick");
            chat.stop();
            tryVerify(() => chat.retryable);
            chat.send(true);
            tryVerify(() => !chat.busy && chat.tail.status === "ok");
            compare(chat.latest.length,4);

            const quick = findChild(dialogue.contentItem,"naomi-quick");
            function aboveHead(box) {
                const head = surface.figure.x + surface.figure.width / 2;
                verify(box.x >= 0 && box.x <= head && box.x + box.width >= head);
                verify(box.y >= 0);
                verify(Math.abs(surface.headBounds.y - box.y - box.height - 8) < 1);
            }
            aboveHead(quick);
            verify(quick.y >= 0 && quick.y + quick.height <= dialogue.height);
            shot("quick");
            // Move the actual layer and wait for the return flight. Neither
            // button should be mistaken for a click during a gesture.
            for (const left of [true, false]) {
                mousePress(actor, x, y);
                const localX = (left ? x : surface.sw - x) - grip.grabOrigin.x;
                mouseMove(grip, localX, y - 48, 20, Qt.LeftButton);
                tryVerify(() => grip.dragging && grip.elapsed > .36);
                mouseRelease(grip, localX, y - 48, Qt.LeftButton);
                tryVerify(() => grip.dockLeft === left && !grip.busy);
                compare(chat.view, "quick");
                verify(quick.x >= 0 && quick.x + quick.width <= dialogue.width);
                aboveHead(quick);
                if (left) shot("quick-left");
            }
            tryVerify(() => input.activeFocus);
            keyClick(Qt.Key_Escape);
            tryVerify(() => !dialogue.visible);
            chat.show("quick");
            tryVerify(() => dialogue.visible && input.activeFocus);
            core.setOption("ai", {model:"long"});
            tryVerify(() => core.ai.options.model === "long");
            compare(core.ai.status,"");
            chat.edit("Расскажи подробнее");
            chat.send();
            tryVerify(() => !chat.busy && chat.tail.text.length > 2000);
            compare(quick.rows.length,3);
            const bubbles = findChild(dialogue.contentItem, "naomi-bubbles");
            tryVerify(() => bubbles.contentHeight > bubbles.height);
            aboveHead(quick);
            tryCompare(quick, "reveal", 1);
            tryCompare(quick, "arrival", 1);
            shot("long");
            const editorPos = input.mapToItem(dialogue.contentItem,0,0);
            bubbles.contentY = 0;
            wait(50);
            compare(input.mapToItem(dialogue.contentItem,0,0),editorPos);
            const tomorrow = new Date();
            tomorrow.setDate(tomorrow.getDate() + 1);
            compare(quick.today(chat.latest,tomorrow.toDateString()).length,0);
            chat.edit("Сохранить");
            mouseClick(dialogue.contentItem,4,4);
            tryVerify(() => !dialogue.visible);
            compare(chat.draft,"Сохранить");
            chat.aside.offer("head.stroked",0);
            tryVerify(() => dialogue.visible && dialogue.passive && !dialogue.contentItem.Window.active);
            const invitation = findChild(dialogue.contentItem, "naomi-invitation");
            tryCompare(invitation, "reveal", 1);
            aboveHead(invitation);
            shot("aside");
            mouseClick(invitation,24,18);
            tryVerify(() => chat.view === "quick");
            tryVerify(() => input.activeFocus && chat.view === "quick");
            compare(input.text,"Сохранить");
            chat.close();
            chat.aside.offer("outfit.changed",1);
            verify(!!chat.aside.text && !chat.aside.cooldown.running);
            chat.show("quick");
            chat.close();
            chat.aside.offer("aside.ready",0);
            const initiative = chat.aside.text;
            verify(!!initiative && chat.aside.cooldown.running);
            chat.aside.offer("head.stroked",1);
            verify(!!chat.aside.text && chat.aside.text !== initiative);
            chat.show("quick");
            verify(quick.y >= 0 && quick.y + quick.height <= dialogue.height);
            chat.show("history");
            const feed = findChild(history.contentItem, "naomi-feed");
            tryVerify(() => chat.messages.count === 6 && feed.contentHeight > feed.height);
            feed.follow = false;
            feed.positionViewAtBeginning();
            wait(120);
            const offset = feed.contentY;
            chat.edit("И ещё немного");
            chat.send();
            tryVerify(() => !chat.busy && chat.messages.count === 8);
            verify(Math.abs(offset - feed.contentY) < 2);
            chat.show("quick");
            core.sharing = true;
            tryVerify(() => !dialogue.visible && !surface.visible);
            chat.show("history");
            verify(!history.visible);
            core.sharing = false;
            chat.show("history");
            tryVerify(() => history.visible);
            chat.query = "ПРИВЕТ";
            chat.page(false);
            tryVerify(() => !chat.paging && chat.messages.count === 2);
            compare(history.dateLabel("2026-12-31"), "31.12.2026");
            chat.edit("Сообщение за фильтром");
            chat.send();
            const returnToDialog = findChild(history.contentItem, "naomiReturnToDialog");
            tryVerify(() => returnToDialog.visible);
            compare(chat.query, "ПРИВЕТ");
            returnToDialog.click();
            tryVerify(() => !chat.busy && !chat.paging && chat.messages.count === 10);
            compare(chat.query, "");
            verify(!returnToDialog.visible);
            chat.secured = true;
            tryVerify(() => !history.visible && !dialogue.visible);
            chat.secured = false;
            chat.hide(-1);
            tryVerify(() => !surface.visible && surface.hidden);
            core.setOption("naomi_hidden_until", Math.floor(Date.now()/1000)+2);
            tryVerify(() => surface.visible && !surface.hidden);
            chat.show("menu");
            tryVerify(() => dialogue.visible && radial.reveal === 1);
            const now = Math.floor(Date.now()/1000);
            mouseClick(hideButton, hideButton.width/2, hideButton.height/2);
            tryVerify(() => surface.hidden);
            verify(surface.until >= now + 300 && surface.until <= Math.floor(Date.now()/1000) + 300);
            chat.restore();
            tryVerify(() => !surface.hidden);
            chat.show("quick");
            tryVerify(() => chat.loaded && dialogue.visible);
            chat.edit("Сохрани меня 🌙");
            chat.close();
            tryVerify(() => !chat.loaded);
            chat.show("quick");
            tryVerify(() => chat.loaded && chat.draft === "Сохрани меня 🌙");
            core.setOption("naomi_output", "unplugged");
            tryVerify(() => !dialogue.visible && !surface.visible);
            core.setOption("naomi_output", "HEADLESS-1");
            tryVerify(() => surface.visible && !dialogue.visible);
            chat.show("history");
            tryVerify(() => history.visible && chat.loaded);
            chat.clear();
            tryVerify(() => !chat.latest.length);
        }
    }
}

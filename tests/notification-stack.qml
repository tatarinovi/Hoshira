pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules"
import "design"

ShellRoot {
    Window {
        id: window
        width: 490
        height: deck.maximumHeight + 32
        visible: true
        Image { anchors.fill: parent; source:"assets/dusk.png"; fillMode: Image.PreserveAspectCrop }
        NotificationStack {
            id: deck
            x: 14
            y: 16
            width: 364
            height: maximumHeight
            atTop: true
            closeLeft: false
            notices: QtObject {
                id: service
                property var link: ({preferences:{}})
                property var banners: []
                property var live: ({})
                property bool paused: false
                property string dismissed: ""
                property string invoked: ""
                function setBannerPaused(key, value) { paused = value; }
                function dismiss(key) { dismissed = key; banners = banners.filter(b => b.key !== key); }
                function invoke(key, action) { invoked = key + ":" + action.identifier; dismiss(key); }
                function post(key, actions, body = "") {
                    const state = Object.assign({}, live);
                    state[key] = {notice:{actions}};
                    live = state;
                    banners = [{key, app:key === "A" ? "Telegram" : "ChatGPT", summary:key === "A" ? "Алина" : "Ответ готов",
                        body:body || (key === "A" ? "Встретимся в семь?" : "Я собрал три варианта оформления."),
                        icon:key === "B" ? Qt.resolvedUrl("assets/dusk.png").toString() : "",image:key === "A" ? Qt.resolvedUrl("assets/dusk.png").toString() : ""}].concat(banners.filter(b => b.key !== key)).slice(0,3);
                }
            }
        }
        Timer { interval: 200; running: true; onTriggered: { try { test.runChecks(); } catch(e) {console.error(e.stack);Qt.quit()} } }
        TestCase {
            id: test
            when: false
            function runChecks() {
                const actions = [{identifier:"default", text:""}, {identifier:"read",text:"Прочитать"}, {identifier:"reply",text:"Ответить"}];
                mouseMove(window.contentItem,456,450);
                service.post("C", []);
                service.post("B", []);
                service.post("A", actions);
                wait(260);
                compare(deck.ordered.length,3);
                compare(deck.ordered[0].entry.key, "A");
                compare(deck.ordered[1].y,8);
                compare(deck.ordered[2].y,16);
                mouseMove(deck,130,45);
                tryCompare(deck,"expanded",true);
                tryCompare(service,"paused",true);
                wait(260);
                verify(deck.ordered[1].y > deck.ordered[0].height);
                verify(deck.ordered[2].y > deck.ordered[1].y + deck.ordered[1].height);
                mouseClick(deck.ordered[0],76,94);
                tryCompare(service,"invoked","A:read");
                wait(260);
                const icon = findChild(deck.ordered[0], "notificationAppIcon");
                tryCompare(icon, "status", Image.Ready);
                const bar = findChild(deck.ordered[0], "notificationDeadline");
                compare(bar.y + bar.height, deck.ordered[0].height);
                mouseClick(deck.ordered[0],338,24);
                tryCompare(service,"dismissed","B");
                wait(260);
                mouseDrag(deck,100,30,160,0,Qt.LeftButton, Qt.NoModifier,50);
                tryCompare(service,"dismissed","C");
                tryCompare(deck,"painted",false);
                mouseMove(window.contentItem,456,450);
                tryCompare(deck,"expanded",false);
                service.post("D", []);
                wait(260);
                const leaving = deck.ordered[0];
                compare(leaving.shift, 0);
                mouseDrag(deck,130,30,65,0,Qt.LeftButton, Qt.NoModifier,30);
                tryCompare(leaving,"shift",0);
                verify(leaving.present);
                verify(leaving.blurVisible);
                mouseDrag(deck,260,30,-140,0,Qt.LeftButton, Qt.NoModifier,50);
                wait(48);
                verify(!leaving.blurVisible);
                verify(leaving.shift < -140 && leaving.opacity > 0 && leaving.opacity < 1);
                tryCompare(service,"dismissed","D");
                tryCompare(deck,"painted",false);
                mouseMove(window.contentItem,456,450);
                tryCompare(deck,"expanded",false);
                deck.atTop = false;
                service.post("B", []);
                service.post("A", actions);
                wait(300);
                compare(deck.ordered[0].y + deck.ordered[0].height, deck.height);
                tryCompare(deck.ordered[1],"y", deck.ordered[0].y - 8);
                mouseClick(deck.ordered[0],120,44);
                tryCompare(service,"invoked","A:default");
                mouseMove(window.contentItem,456,450);
                tryCompare(service,"paused",false);
                const lines = "Первая\nВторая\nТретья\nЧетвёртая\nПятая\nШестая";
                service.post("A", actions, lines);
                service.post("B", actions, "Длинное сообщение ".repeat(24));
                service.post("C", actions, "Я".repeat(350));
                wait(350);
                mouseMove(deck, 130, deck.height - 42);
                tryCompare(deck, "expanded", true);
                wait(350);
                let bottom = deck.height;
                for (const card of deck.ordered) {
                    const body = findChild(card, "bannerBody");
                    compare(body.lineCount, 5);
                    verify(body.truncated);
                    verify(body.mapToItem(card, 0, body.height).y <= card.height - 44);
                    verify(card.y >= 0 && card.y + card.height <= bottom);
                    bottom = card.y;
                }
                mouseClick(deck.ordered[0], 76, deck.ordered[0].height - 26);
                tryCompare(service,"invoked","C:read");
                console.log("BANNER_STACK_PASS");
                Qt.quit();
            }
        }
    }
}

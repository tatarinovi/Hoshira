pragma ComponentBehavior: Bound
import QtQuick
import "../i18n/ru/NaomiLines.js" as Lines

QtObject {
    id: aside
    property bool allowed: false
    property bool initiativeAllowed: true
    property string text: ""
    property real shownAt: 0
    property var deadlines: ({})
    property var recent: []
    property var lastReaction: ({})
    readonly property Timer cooldown: Timer { interval: 300000 }
    readonly property Timer expiry: Timer { interval: 12000; onTriggered: aside.text = "" }
    onAllowedChanged: if (!allowed) text = ""

    function period(hour: int): string {
        return hour < 6 || hour >= 23 ? "night" : hour < 11 ? "morning" : hour < 18 ? "day" : "evening";
    }
    function offer(key: string, chance = Math.random()): void {
        const event = Lines.events[key];
        if (!allowed || !event?.lines) return;
        const now = Date.now();
        const current = period(new Date(now).getHours());
        let lines = event.lines.filter(line => line.periods.includes(current));
        if (event.reactive) {
            // Источник выдаёт одно событие на жест. Избегаем повтора фразы,
            // но даже серия жестов не расходует запас инициативных реплик.
            lines = lines.filter(line => line.id !== lastReaction[key]);
        } else {
            if (!initiativeAllowed || text || cooldown.running || now < deadlines[event.scenario]
                || chance >= event.probability) return;
            recent = recent.filter(item => now - item.time < 86400000);
            lines = lines.filter(line => !(now < deadlines[line.id])
                && !recent.some(item => item.id === line.id));
        }
        let draw = Math.random() * lines.reduce((total, line) => total + line.weight, 0);
        const line = lines.find(candidate => (draw -= candidate.weight) < 0);
        if (!line) return;
        if (event.reactive) lastReaction[key] = line.id;
        else {
            deadlines[event.scenario] = now + event.cooldown * 1000;
            deadlines[line.id] = now + line.cooldown * 1000;
            recent = recent.concat([{id: line.id, time: now}]).slice(-12);
            cooldown.start();
        }
        expiry.restart();
        shownAt = now;
        text = line.text;
    }
}

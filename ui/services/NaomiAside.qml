pragma ComponentBehavior: Bound
import QtQuick
import "../i18n/ru/NaomiLines.js" as Lines

QtObject {
    id: aside
    property bool allowed: false
    property string text: ""
    property real shownAt: 0
    property var deadlines: ({})
    property var recent: []
    readonly property Timer cooldown: Timer { interval: 300000 }
    readonly property Timer expiry: Timer { interval: 12000; onTriggered: aside.text = "" }
    onAllowedChanged: if (!allowed) text = ""

    function offer(key: string, chance = Math.random()): void {
        const event = Lines.events[key];
        const now = Date.now();
        if (!allowed || !event || cooldown.running || now < deadlines[key] || chance >= event.probability) return;
        const hour = new Date(now).getHours();
        const period = hour < 6 || hour >= 23 ? "night" : hour < 11 ? "morning" : hour < 18 ? "day" : "evening";
        recent = recent.filter(item => now - item.time < 86400000);
        const lines = event.lines.filter(line => line.periods.includes(period)
            && !(now < deadlines[line.id]) && !recent.some(item => item.id === line.id));
        let draw = Math.random() * lines.reduce((total, line) => total + line.weight, 0);
        const line = lines.find(candidate => (draw -= candidate.weight) < 0);
        if (!line) return;
        deadlines[key] = now + event.cooldown * 1000;
        deadlines[line.id] = now + line.cooldown * 1000;
        recent = recent.concat([{id: line.id, time: now}]).slice(-12);
        cooldown.start();
        expiry.restart();
        shownAt = now;
        text = line.text;
    }
}

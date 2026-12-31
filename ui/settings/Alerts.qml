pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../services"
import "../design"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    readonly property var rules: prefs.notice_rules ?? ({})
    readonly property var apps: [...new Set(Object.keys(rules).concat(
        link.notices.map(n => n.app), link.snoozed.map(n => n.app)))].filter(Boolean)
    property string selected: ""
    readonly property var rule: rules[selected] ?? ({})
    spacing: 16
    function setRule(key: string, value: bool): void {
        const updated=Object.assign({},rules);
        const row=Object.assign({banner:true,history:true,sound:true,progress:true},rule);
        row[key]=value;
        if (row.banner && row.sound && row.history && row.progress) delete updated[selected];
        else updated[selected]=row;
        link.setOption("notice_rules",updated);
    }
    SettingsGroup {
        heading: Tr.t("alerts.quietMode")
        icon: "quiet"
        SettingToggle {
            text: Tr.t("common.manualDnd")
            current: page.link.quiet
            onEdited: state => page.link.send({v:1,op:"set",key:"do_not_disturb",value:state})
        }
        PageText {
            text: page.link.quietUntil ? Tr.t("common.quietUntilPrefix") + Qt.formatDateTime(new Date(page.link.quietUntil), "dd.MM · HH:mm") : Tr.t("alerts.temporaryQuiet")
            color: page.link.quietUntil ? Tokens.accent : Tokens.text
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [["15m",Tr.t("common.value15Min")], ["1h",Tr.t("aiUsageSettings.oneHour")], ["tomorrow",Tr.t("common.tomorrowMorning")], ["off",Tr.t("common.finish")]]
                ActionButton {
                    required property var modelData
                    text: modelData[1]
                    visible: modelData[0] !== "off" || page.link.quietUntil > 0
                    onClicked: page.link.temporaryQuiet(modelData[0])
                }
            }
        }
        SettingToggle {
            text: Tr.t("common.enableSchedule")
            current: !!page.prefs.quiet_schedule
            onEdited: state => page.link.setOption("quiet_schedule",state)
        }
        RowLayout {
            visible: !!page.prefs.quiet_schedule
            Repeater {
                model: [[Tr.t("common.from"),"quiet_start",1320],[Tr.t("common.until"),"quiet_end",480]]
                RowLayout {
                    id: timeRow
                    required property var modelData
                    readonly property int minutes: page.prefs[modelData[1]] ?? modelData[2]
                    readonly property string formatted: String(Math.floor(minutes/60)).padStart(2,"0")+":"+String(minutes%60).padStart(2,"0")
                    PageText {text:timeRow.modelData[0]}
                    Field {
                        id: time
                        Layout.preferredWidth: 96
                        font.family: Tokens.numberFont
                        text: timeRow.formatted
                        Accessible.name: timeRow.modelData[0] + Tr.t("common.clockMinutes")
                        maximumLength:5
                        validator: RegularExpressionValidator {regularExpression: /([01][0-9]|2[0-3]):[0-5][0-9]/}
                        color:acceptableInput ? Tokens.text : Tokens.warning
                        onEditingFinished: {
                            if (acceptableInput && text !== timeRow.formatted)
                                page.link.setOption(timeRow.modelData[1],Number(text.slice(0,2))*60+Number(text.slice(3)));
                            text=Qt.binding(()=>timeRow.formatted);
                        }
                    }
                    ResetButton {
                        field:time.Accessible.name
                        enabled:timeRow.minutes!==timeRow.modelData[2]
                        onClicked:page.link.setOption(timeRow.modelData[1],timeRow.modelData[2])
                    }
                }
            }
        }
        PageText {
            Layout.fillWidth:true
            wrapMode:Text.Wrap
            text: page.prefs.quiet_schedule
                ? Tr.t("alerts.withoutTimeInterval")
                : Tr.t("alerts.soundBannersNotifications")
        }
    }
    SettingsGroup {
        heading: Tr.t("alerts.bannersHistory")
        icon: "bell"
        SettingRange {
            title:Tr.t("common.showBanner")
            minimum:2; maximum:20; suffix:Tr.t("common.seconds")
            current:page.prefs.banner_seconds ?? 5
            resetValue:5
            onEdited:number=>page.link.setOption("banner_seconds",Math.round(number))
        }
        SettingToggle {
            text:Tr.t("common.soundNotifications")
            current:!!page.prefs.notice_sound
            onEdited:state=>page.link.setOption("notice_sound",state)
        }
        SettingToggle {
            text: Tr.t("common.persistNotifications")
            current: !!page.prefs.persist_notifications
            onEdited: state => page.link.setOption("persist_notifications", state)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.prefs.persist_notifications
                ? Tr.t("alerts.persistentHistoryHint")
                : Tr.t("alerts.temporaryHistoryHint")
        }
        PageText {
            Layout.fillWidth: true
            visible: page.link.notificationStorageError
            wrapMode: Text.Wrap
            color: Tokens.warning
            text: page.prefs.persist_notifications
                ? Tr.t("alerts.fileAccessFailed")
                : Tr.t("alerts.fileRemovalFailed")
        }
        SettingChoices {
            title:Tr.t("alerts.notificationRetention")
            current:page.prefs.retention_minutes ?? 0
            options:[[0,page.prefs.persist_notifications ? Tr.t("common.defaultValue") : Tr.t("alerts.untilCoreStops")],[15,Tr.t("common.value15Min")],[60,Tr.t("alerts.hour")],[1440,Tr.t("alerts.day")],[10080,Tr.t("common.week")]]
            onChosen:value=>page.link.setOption("retention_minutes",value)
        }
    }
    SettingsGroup {
        heading: Tr.t("common.rulesApps")
        icon: "rules"
        PageText { Layout.fillWidth:true; wrapMode:Text.Wrap; text:Tr.t("alerts.senderHint") }
        ListView {
            id: senders
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.itemHeight + 4
            visible: page.apps.length > 0
            orientation: ListView.Horizontal
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            reuseItems: true
            spacing: 8
            model: page.apps
            delegate: ActionButton {
                required property string modelData
                width: Math.min(220, implicitWidth)
                text: modelData
                selected: page.selected === modelData
                onClicked: page.selected = modelData
            }
            WheelHandler {
                target: null
                onWheel: event => {
                    const delta = event.pixelDelta.y || event.angleDelta.y / 2;
                    senders.contentX = Math.max(0, Math.min(senders.contentWidth - senders.width, senders.contentX - delta));
                }
            }
        }
        RowLayout {
            Field {
                id: sender
                Layout.fillWidth:true
                placeholderText:Tr.t("alerts.name")
                Accessible.name: placeholderText
                maximumLength:80
                onAccepted: if (choose.enabled) choose.click()
            }
            ActionButton {
                id:choose
                text:Tr.t("common.choose")
                enabled:!!sender.text.trim() && !["__proto__","constructor","prototype"].includes(sender.text.trim())
                onClicked:{page.selected=sender.text.trim();sender.clear();}
            }
        }
        PageText {visible:!!page.selected; text:page.selected; color:Tokens.accent; Layout.fillWidth:true}
        Repeater {
            model: [["banner",Tr.t("alerts.banner")],["progress",Tr.t("alerts.progress")],["sound",Tr.t("alerts.sound")],["history",Tr.t("alerts.history")]]
            SettingToggle {
                required property var modelData
                visible:!!page.selected
                text:modelData[1]
                current:page.rule[modelData[0]] ?? true
                resetValue:true
                onEdited: state => page.setRule(modelData[0],state)
            }
        }
    }
}

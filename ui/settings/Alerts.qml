pragma ComponentBehavior: Bound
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
        heading: "Режим тишины"
        icon: "quiet"
        SettingToggle {
            text: "Не беспокоить вручную"
            current: page.link.quiet
            onEdited: state => page.link.send({v:1,op:"set",key:"do_not_disturb",value:state})
        }
        PageText {
            text: page.link.quietUntil ? "Тишина до " + Qt.formatDateTime(new Date(page.link.quietUntil), "dd.MM · HH:mm") : "Тишина на время"
            color: page.link.quietUntil ? Tokens.accent : Tokens.text
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [["15m","15 мин"], ["1h","1 час"], ["tomorrow","Завтра в 09:00"], ["off","Завершить"]]
                ActionButton {
                    required property var modelData
                    text: modelData[1]
                    visible: modelData[0] !== "off" || page.link.quietUntil > 0
                    onClicked: page.link.temporaryQuiet(modelData[0])
                }
            }
        }
        SettingToggle {
            text: "Включать по расписанию"
            current: !!page.prefs.quiet_schedule
            onEdited: state => page.link.setOption("quiet_schedule",state)
        }
        RowLayout {
            visible: !!page.prefs.quiet_schedule
            Repeater {
                model: [["С","quiet_start",1320],["До","quiet_end",480]]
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
                        Accessible.name: timeRow.modelData[0] + " · часы и минуты"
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
                ? "Без звука и баннеров. Время местное, можно задать интервал через полночь."
                : "Отключает звук и баннеры уведомлений"
        }
    }
    SettingsGroup {
        heading: "Баннеры и история"
        icon: "bell"
        SettingRange {
            title:"Показывать баннер"
            minimum:2; maximum:20; suffix:" с"
            current:page.prefs.banner_seconds ?? 5
            resetValue:5
            onEdited:number=>page.link.setOption("banner_seconds",Math.round(number))
        }
        SettingToggle {
            text:"Звук новых уведомлений"
            current:!!page.prefs.notice_sound
            onEdited:state=>page.link.setOption("notice_sound",state)
        }
        SettingToggle {
            text: "Сохранять историю на диске"
            current: !!page.prefs.persist_notifications
            onEdited: state => page.link.setOption("persist_notifications", state)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.prefs.persist_notifications
                ? "Текст и напоминания сохраняются в вашем профиле. Выключение удалит файл истории. По умолчанию записи хранятся 7 дней."
                : "История и напоминания хранятся в памяти до выхода из сеанса или остановки ядра."
        }
        PageText {
            Layout.fillWidth: true
            visible: page.link.notificationStorageError
            wrapMode: Text.Wrap
            color: Tokens.warning
            text: page.prefs.persist_notifications
                ? "Ошибка доступа к истории. На диске может остаться предыдущая копия. Новые сообщения доступны в памяти."
                : "Не удалось удалить историю с диска. Проверьте права на каталог уведомлений."
        }
        SettingChoices {
            title:"Срок хранения уведомлений"
            current:page.prefs.retention_minutes ?? 0
            options:[[0,page.prefs.persist_notifications ? "По умолчанию" : "До остановки ядра"],[15,"15 мин"],[60,"Час"],[1440,"Сутки"],[10080,"Неделя"]]
            onChosen:value=>page.link.setOption("retention_minutes",value)
        }
    }
    SettingsGroup {
        heading: "Правила приложений"
        icon: "rules"
        PageText { Layout.fillWidth:true; wrapMode:Text.Wrap; text:"Выберите отправителя или введите его имя из уведомления. Отключение истории удалит записи и напоминания этого отправителя." }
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
                placeholderText:"Имя отправителя"
                Accessible.name: placeholderText
                maximumLength:80
                onAccepted: if (choose.enabled) choose.click()
            }
            ActionButton {
                id:choose
                text:"Выбрать"
                enabled:!!sender.text.trim() && !["__proto__","constructor","prototype"].includes(sender.text.trim())
                onClicked:{page.selected=sender.text.trim();sender.clear();}
            }
        }
        PageText {visible:!!page.selected; text:page.selected; color:Tokens.accent; Layout.fillWidth:true}
        Repeater {
            model: [["banner","Показывать баннеры"],["progress","Показывать ход операций в острове"],["sound","Разрешить звук"],["history","Сохранять в истории"]]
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

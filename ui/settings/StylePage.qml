pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../modules"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    spacing: 14
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 112
        radius: 18
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Tokens.light ? Qt.tint(Tokens.panel, Qt.alpha(Tokens.accent, 0.3)) : Qt.darker(Tokens.accent, 3.8) }
            GradientStop { position: 1; color: Qt.lighter(Tokens.glass, 1.6) }
        }
        Glass {
            anchors.centerIn: parent
            width: sample.implicitWidth + 44
            height: 58
            RowLayout {
                id: sample
                anchors.centerIn: parent
                spacing: Tokens.gap * 2
                Rectangle {
                    implicitWidth: 32; implicitHeight: 32; radius: Tokens.radius
                    color: Tokens.panelSelection
                    PageText { anchors.centerIn: parent; font.family: Tokens.numberFont; text: "1"; color: Tokens.text }
                }
                PageText { heading: true; text: "Sorae" }
                PageText { font.family: Tokens.numberFont; text: "18:42"; color: Tokens.accent; font.pixelSize: Tokens.subtitle }
            }
        }
    }
    SettingsGroup {
        heading: "Цвета интерфейса"
        icon: "palette"
        readonly property bool autoAccent: !!page.prefs.auto_accent
        readonly property bool autoGlass: !!page.prefs.auto_tint
        id: theme
        SettingChoices {
            title: "Переключение темы"
            options: [["manual","Фиксированная"],["schedule","По времени"],["wallpaper","По яркости обоев"]]
            current: page.prefs.theme_mode ?? "manual"
            onChosen: mode => page.link.setOption("theme_mode", mode)
        }
        RowLayout {
            visible: page.prefs.theme_mode === "schedule"
            Repeater {
                model: [["Светлая","light_start",480],["Тёмная","dark_start",1170]]
                RowLayout {
                    id: timeRow
                    required property var modelData
                    readonly property int minutes: page.prefs[modelData[1]] ?? modelData[2]
                    readonly property int other: modelData[1] === "light_start"
                        ? page.prefs.dark_start ?? 1170 : page.prefs.light_start ?? 480
                    readonly property string formatted: String(Math.floor(minutes/60)).padStart(2,"0")+":"+String(minutes%60).padStart(2,"0")
                    PageText {text:timeRow.modelData[0]}
                    Field {
                        id: time
                        objectName: timeRow.modelData[1]
                        Layout.preferredWidth: 96
                        text: timeRow.formatted
                        Accessible.name: timeRow.modelData[0] + " · часы и минуты"
                        maximumLength:5
                        validator: RegularExpressionValidator {regularExpression: /([01][0-9]|2[0-3]):[0-5][0-9]/}
                        readonly property int candidate: acceptableInput ? Number(text.slice(0,2))*60 + Number(text.slice(3)) : -1
                        readonly property bool valid: acceptableInput && candidate !== timeRow.other
                        color: valid ? Tokens.text : Tokens.warning
                        Hint {
                            showing: time.activeFocus && time.acceptableInput && !time.valid
                            text: "Выберите разное время для светлой и тёмной темы"
                        }
                        onActiveFocusChanged: if (!activeFocus && !valid) text = Qt.binding(() => timeRow.formatted)
                        onEditingFinished: {
                            if (valid && candidate !== timeRow.minutes)
                                page.link.setOption(timeRow.modelData[1], candidate);
                            text = Qt.binding(() => timeRow.formatted);
                        }
                    }
                    ResetButton {
                        field:time.Accessible.name
                        enabled:timeRow.minutes!==timeRow.modelData[2]
                        hint: timeRow.other === timeRow.modelData[2] ? "Сбросить оба времени" : "По умолчанию"
                        onClicked: {
                            if (timeRow.other === timeRow.modelData[2])
                                page.link.send({v:1,op:"set",key:"preferences",value:{light_start:480,dark_start:1170}});
                            else page.link.setOption(timeRow.modelData[1],timeRow.modelData[2]);
                        }
                    }
                }
            }
        }
        PageText {
            visible: page.prefs.theme_mode === "wallpaper"
            text: "Тема зависит от яркости обоев основного экрана."
        }
        SettingChoices {
            visible: (page.prefs.theme_mode ?? "manual") === "manual"
            title: "Тема"
            options: [["dark","Тёмная"],["light","Светлая"]]
            current: page.prefs.theme ?? "dark"
            onChosen: choice => page.link.setOption("theme", choice)
        }
        SettingChoices {
            title: "Источник цветов"
            options: [["manual","Вручную"],["auto","Из обоев"]]
            current: theme.autoAccent !== theme.autoGlass ? "mixed" : theme.autoAccent ? "auto" : "manual"
            onChosen: mode => page.link.send({v:1, op:"set", key:"preferences",
                value:{auto_accent:mode==="auto", auto_tint:mode==="auto"}})
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: theme.autoAccent !== theme.autoGlass
                ? (theme.autoAccent ? "Акцент подбирается из обоев, фон задан вручную." : "Фон подбирается из обоев, акцент задан вручную.")
                : theme.autoAccent ? "Акцент и фон панелей следуют за обоями активного экрана."
                : "Акцент выделяет кнопки и переключатели. Оттенок стекла задаёт цвет фона панелей и окон."
        }
        PaletteRow {
            visible: !theme.autoAccent
            title: "Акцент"
            current: Tokens.sourceAccent.toString()
            colors: ["#a8e6d2","#8bd3ff","#c1b2ff","#f2accc","#ffbb95","#f5d686"]
            onChosen: hex => page.link.setOption("accent",hex)
        }
        PaletteRow {
            visible: !theme.autoGlass
            title: "Оттенок стекла"
            current: Tokens.sourceTint.toString()
            colors: ["#242d3b","#172132","#162c29","#30283e","#3c2b31","#17191e"]
            onChosen: hex => page.link.setOption("tint",hex)
        }
    }
    SettingsGroup {
        heading: "Шрифты и прозрачность"
        icon: "settings"
        Appearance { id: appearance; link: page.link; Layout.fillWidth: true }
    }
    SettingsGroup {
        heading: "Масштаб и движение"
        icon: "effects"
        visible: !appearance.editing
        ColumnLayout {
            visible: !appearance.editing
            Layout.fillWidth: true
            spacing: 9
            Repeater {
                model: [
                    ["Размер текста","text_size",12,17,14," px"],
                    ["Радиус скругления","radius",0,20,12," px"],
                    ["Интервалы","spacing",6,12,8," px"],
                    ["Длительность анимаций","motion",0,200,100," %"]
                ]
                SettingRange {
                    required property var modelData
                    title: modelData[0]; minimum: modelData[2]; maximum: modelData[3]; suffix: modelData[5]
                    current: page.prefs[modelData[1]] ?? modelData[4]
                    resetValue: modelData[4]
                    step: modelData[1] === "motion" ? 10 : 1
                    onEdited: number => page.link.setOption(modelData[1], Math.round(number))
                }
            }
            ActionButton {
                visible: Tokens.light || (page.prefs.theme_mode ?? "manual") !== "manual" || (page.prefs.light_start ?? 480)!==480 || (page.prefs.dark_start ?? 1170)!==1170 || appearance.fontsChanged || page.link.surfaceOpacity !== 62 || !!page.prefs.auto_accent || !!page.prefs.auto_tint
                    || page.prefs.accent !== "#a8e6d2" || page.prefs.tint !== "#242d3b" || page.prefs.text_size !== 14
                    || page.prefs.radius !== 12 || page.prefs.spacing !== 8 || page.prefs.motion !== 100
                text: "Восстановить оформление по умолчанию"
                Layout.alignment: Qt.AlignRight
                onClicked: page.link.send({v:1, op:"set",key:"reset_appearance",value:true})
            }
        }
    }
}

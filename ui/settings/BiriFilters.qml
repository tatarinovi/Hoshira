pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: editor
    required property var saved
    required property var windows
    readonly property var choices: [["off","Выкл."],["warm","Ночной"],["mono","Серый"],["vivid","Насыщенный"],["invert","Инверсия"]]
    property var draft: null
    readonly property var values: draft ?? saved
    readonly property bool dirty: !!draft && Object.keys(saved).some(k => saved[k] !== draft[k])
    signal apply(var filters)
    function edit(key: string, value: var): void {
        const updated=Object.assign({},values);
        updated[key]=value;
        draft=updated;
    }
    spacing: 8
    SettingChoices {
        title: "Фильтр экрана"
        options: editor.choices
        current: editor.values.display
        onChosen: value => editor.edit("display",value)
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Фильтр экрана работает в прямом сеансе Biri с DRM"
    }
    SettingChoices {
        title: "Шейдер окна"
        options: editor.choices
        current: editor.values.window
        onChosen: value => editor.edit("window",value)
    }
    RowLayout {
        visible: editor.values.window!=="off" || editor.values.app!==""
        Field {
            Layout.fillWidth: true
            placeholderText: "Идентификатор приложения (app-id)"
            text: editor.values.app
            maximumLength: 128
            validator: RegularExpressionValidator { regularExpression: /[a-zA-Z0-9._-]*/ }
            onTextEdited: editor.edit("app",text)
        }
        ResetButton { field:"Приложение";enabled:!!editor.values.app;onClicked:editor.edit("app","") }
    }
    Flow {
        visible: editor.values.window!=="off"
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [...new Set(editor.windows.map(w=>w.app_id).filter(a=>a && /^[A-Za-z0-9._-]{1,55}$/.test(a)))]
            ActionButton {
                required property string modelData
                text: modelData
                selected: editor.values.app===modelData
                onClicked: editor.edit("app",modelData)
            }
        }
    }
    SettingRange {
        visible: editor.values.display==="warm" || editor.values.window==="warm"
        title: "Температура белого"
        minimum: 2500; maximum: 6500; step: 100; suffix: " К"
        current: editor.values.kelvin; resetValue: 4000
        onEdited: value => editor.edit("kelvin",value)
    }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        ActionButton {
            text:"Применить фильтры"
            selected: enabled
            enabled: editor.dirty && (editor.values.window==="off" || !!editor.values.app)
            onClicked: editor.apply(editor.values)
        }
        ActionButton { text:"Отменить";visible:editor.dirty;onClicked:editor.draft=null }
        ActionButton {
            text:"Сбросить фильтры"
            visible: editor.values.app!=="" || editor.values.kelvin!==4000 || editor.values.display!=="off" || editor.values.window!=="off"
            onClicked: editor.draft=({app:"",kelvin:4000,display:"off",window:"off"})
        }
    }
}

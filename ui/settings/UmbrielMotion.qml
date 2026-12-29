pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    Layout.fillWidth: true
    enabled: source.ready && !source.busy
    spacing: 16

    SettingsGroup {
        heading: "Движение окон Umbriel"
        icon: "play"
        description: "Общие параметры действуют на переходы без собственных настроек."
        UmbrielMotionToggle {
            id: master
            source: page.source
            path: "animation.enabled"
            text: "Анимации композитора"
            fallback: true
        }
        UmbrielMotionCurve {
            visible: master.current
            source: page.source
            section: "animation"
            fallback: ""
        }
    }

    SettingsGroup {
        id: transition
        heading: "Настройка переходов"
        icon: "window"
        readonly property var events: [
            { key: "windows_in", name: "Открытие", spring: 900, scale: 0.5, shader: "reveal" },
            { key: "windows_out", name: "Закрытие", spring: 1400, scale: 0.8, shader: "reveal" },
            { key: "windows_minimize", name: "Сворачивание", spring: 1200, scale: 0.5 },
            { key: "windows_move", name: "Перемещение", spring: 800, shader: "squash" },
            { key: "windows_resize", name: "Изменение размера", spring: 900 },
            { key: "windows_opacity", name: "Прозрачность", spring: 900 },
            { key: "border", name: "Цвет рамки", spring: 900, shader: "" },
            { key: "dim_unfocused", name: "Потеря фокуса", dim: 0, shader: "" },
            { key: "dialogs", name: "Диалоги", dim: 0.3 },
            { key: "workspaces", name: "Рабочие столы", spring: 800, shader: "workspace_wipe" },
            { key: "scratchpad", name: "Выпадающие окна", spring: 800, dim: 0.8, shader: "reveal" },
            { key: "layers", name: "Панели и меню", shader: "reveal" }
        ]
        property string eventKey: "windows_in"
        readonly property var event: events.find(item => item.key === eventKey)
        readonly property string section: "animation." + eventKey
        readonly property bool windowStyle: eventKey === "windows_in" || eventKey === "windows_out"
        readonly property string stylePath: section + ".style"

        UmbrielMotionChoices {
            objectName: "umbriel-event"
            title: ""
            current: transition.eventKey
            options: transition.events.map(item => [item.key, item.name])
            onChosen: value => transition.eventKey = value
        }
        PageText {
            visible: !master.current
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Анимации выключены. Затемнение и размытие по-прежнему действуют без перехода."
        }
        UmbrielMotionToggle {
            id: animate
            visible: master.current
            source: page.source
            path: transition.section + ".enabled"
            text: "Анимировать переход"
            fallback: transition.eventKey !== "layers"
        }
        UmbrielMotionNumber {
            visible: transition.event.dim !== undefined
            source: page.source
            path: transition.section + ".dim"
            title: transition.eventKey === "dim_unfocused" ? "Затемнение окна" : "Затемнение фона"
            fallback: transition.event.dim ?? 0
            maximum: 100
            percent: true
            decimals: 2
        }
        UmbrielMotionToggle {
            visible: transition.eventKey === "scratchpad"
            source: page.source
            path: "animation.scratchpad.blur"
            text: "Размывать фон за выпадающим окном"
            fallback: false
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.max(6, Tokens.gap)
            visible: master.current && animate.current
            UmbrielMotionPreset {
                id: shader
                source: page.source
                path: transition.section + ".effect"
                kind: "animation"
                title: "Эффект перехода"
                visible: transition.event.shader !== undefined && (options.length > 1 || canReset)
                bundled: transition.event.shader === "workspace_wipe" ? [["workspace_wipe", "Шторка"]]
                    : transition.event.shader === "squash" ? [["squash", "Сжатие"]]
                    : transition.event.shader === "reveal" ? [["reveal", "Шторка"]] : []
            }
            PageText {
                visible: shader.visible && shader.bundled.length > 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: shader.workspace ? "Шторка подключает штатный шейдер и включает раскрытие рабочего стола."
                    : "Выбор штатного шейдера подключает его файл. При отключении эффекта файл остаётся в списке."
            }
            UmbrielMotionChoices {
                id: style
                visible: shader.workspace || (transition.windowStyle && !shader.current)
                objectName: transition.stylePath
                title: "Тип анимации"
                current: page.source.get(transition.stylePath, shader.workspace ? "slide" : "popin")
                canReset: shader.workspace ? shader.canReset : page.source.has(transition.stylePath)
                options: {
                    if (shader.workspace) {
                        const types = [["slide", "Сдвиг"]];
                        if (shader.current || shader.options.some(item => item[0] === "workspace_wipe"))
                            types.push(["reveal", "Раскрытие"]);
                        return types;
                    }
                    const values = [["popin", "С масштабом"], ["zoom", "Приближение"],
                                    ["slide", "Сдвиг"], ["fade", "Затухание"]];
                    if (transition.eventKey === "windows_in") values.push(["none", "Без эффекта"]);
                    return values;
                }
                onChosen: value => {
                    if (shader.workspace && value === "reveal" && !shader.current) shader.chosen("workspace_wipe");
                    else if (shader.workspace && value === "slide" && shader.current === "workspace_wipe") shader.chosen("");
                    else page.source.set(transition.stylePath, value);
                }
                onReset: {
                    if (shader.workspace) shader.reset();
                    else page.source.reset(transition.stylePath);
                }
            }
            UmbrielMotionNumber {
                visible: transition.eventKey === "windows_minimize" || (style.visible && style.current === "popin")
                source: page.source
                path: transition.section + ".scale"
                title: transition.eventKey === "windows_in" ? "Начальный размер" : "Конечный размер"
                fallback: transition.event.scale ?? 0.5
                minimum: 10
                maximum: 100
                percent: true
                decimals: 2
            }
            UmbrielMotionCurve {
                visible: !style.visible || style.current !== "none"
                source: page.source
                section: transition.section
                fallback: page.source.get("animation.curve", transition.event.spring
                    ? "spring:1," + transition.event.spring : "easeout")
            }
        }
    }

    SettingsGroup {
        visible: master.current
        heading: "Перетаскивание окон"
        icon: "mouse"
        description: "Края окна отстают от указателя и возвращаются на место после остановки."
        UmbrielMotionToggle {
            id: physics
            source: page.source
            path: "animation.windows_drag.physics"
            text: "Упругое движение"
            fallback: false
        }
        Repeater {
            model: physics.current ? [
                ["stiffness", "Жёсткость", 1, 10000, 1, 36, ""],
                ["damping", "Затухание", 1, 100, 0.1, 6.5, ""],
                ["coupling", "Связь точек", 0, 10000, 1, 100, ""],
                ["pointer_response", "Отклик на движение", 0, 10, 0.1, 2, ""],
                ["max_displacement_px", "Предел смещения", 1, 4000, 1, 200, " пкс"],
                ["settle_after_pause_s", "Сброс после паузы", 0.1, 5, 0.01, 0.25, " с"]
            ] : []
            UmbrielMotionNumber {
                required property var modelData
                source: page.source
                path: "animation.windows_drag." + modelData[0]
                title: modelData[1]
                minimum: modelData[2]
                maximum: modelData[3]
                step: modelData[4]
                decimals: 3
                fallback: modelData[5]
                suffix: modelData[6]
            }
        }
    }
}

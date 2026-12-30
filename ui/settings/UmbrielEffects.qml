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
        heading: "Размытие фона"
        icon: "effects"
        description: "По правилам окон и слоёв или по запросу приложения"
        UmbrielMotionToggle {
            id: blur
            source: page.source
            path: "appearance.blur.enabled"
            text: "Размывать фон"
            fallback: true
        }
        ColumnLayout {
            Layout.fillWidth: true
            visible: blur.current
            spacing: Math.max(6, Tokens.gap)
            UmbrielMotionToggle {
                source: page.source
                path: "appearance.blur.client_requests"
                text: "Разрешить приложениям запрашивать размытие"
                fallback: true
            }
            UmbrielMotionToggle {
                source: page.source
                path: "appearance.blur.optimized"
                text: "Размывать только обои"
                fallback: true
            }
            UmbrielMotionNumber {
                source: page.source
                path: "appearance.blur.radius"
                title: "Радиус размытия"
                maximum: 100
                fallback: 5
            }
            UmbrielMotionNumber {
                source: page.source
                path: "appearance.blur.passes"
                title: "Число проходов"
                maximum: 8
                fallback: 2
            }
            Repeater {
                model: [
                    ["brightness", "Яркость", 0.9, 200],
                    ["contrast", "Контрастность", 0.9, 200],
                    ["saturation", "Насыщенность", 1.1, 200],
                    ["noise", "Зернистость", 0.02, 100]
                ]
                UmbrielMotionNumber {
                    required property var modelData
                    source: page.source
                    path: "appearance.blur." + modelData[0]
                    title: modelData[1]
                    fallback: modelData[2]
                    maximum: modelData[3]
                    percent: true
                    decimals: 2
                }
            }
        }
    }

    SettingsGroup {
        heading: "Визуальные фильтры"
        icon: "palette"
        description: "Файл встроенного эффекта остаётся подключённым для других правил даже после отключения эффекта"
        UmbrielMotionPreset {
            id: borderEffect
            source: page.source
            path: "effects.border"
            kind: "border"
            title: "Рамки окон"
            bundled: [["pulse", "Пульсация"], ["audio", "В такт звуку"]]
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: borderEffect.current === "audio"
            text: "Нужен источник спектра effect-audio v2"
        }
        UmbrielMotionToggle {
            source: page.source
            path: "effects.border_unfocused"
            text: "Анимировать рамки неактивных окон"
            fallback: false
        }
        UmbrielMotionPreset {
            source: page.source
            path: "effects.window"
            kind: "window"
            title: "Содержимое окон"
            bundled: [["scanlines", "Строки развёртки"]]
        }
        UmbrielMotionPreset {
            source: page.source
            path: "effects.cursor"
            kind: "cursor"
            title: "Курсор"
            bundled: [["glow", "Свечение"], ["trail", "Шлейф"], ["trail-path", "Длинный шлейф"]]
        }
        UmbrielMotionPreset {
            source: page.source
            path: "effects.screen"
            kind: "screen"
            title: "Весь экран"
            bundled: [["vignette", "Виньетка"]]
        }
        UmbrielMotionNumber {
            source: page.source
            path: "effects.max_fps"
            title: "Частота эффектов"
            maximum: 240
            fallback: 0
            suffix: " кадр/с"
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "0 — частота монитора"
        }
    }

    SettingsGroup {
        heading: "Захват экрана"
        icon: "capture"
        description: "При демонстрации заменяет фильтр выбранного монитора"
        UmbrielMotionPreset {
            source: page.source
            path: "effects.screen_cast"
            kind: "screen"
            title: "Фильтр при захвате"
            bundled: [["vignette", "Виньетка"]]
        }
        UmbrielMotionToggle {
            source: page.source
            path: "effects.in_capture"
            text: "Включать фильтры в снимки и трансляции"
            fallback: false
        }
    }
}

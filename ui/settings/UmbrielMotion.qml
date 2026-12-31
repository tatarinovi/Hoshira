pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        heading: Tr.t("umbrielMotion.motionWindowsUmbriel")
        icon: "play"
        description: Tr.t("umbrielMotion.generalParametersTransitionsWithoutSettings")
        UmbrielMotionToggle {
            id: master
            source: page.source
            path: "animation.enabled"
            text: Tr.t("common.animations")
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
        heading: Tr.t("umbrielMotion.settings")
        icon: "window"
        readonly property var events: [
            { key: "windows_in", name: Tr.t("umbrielMotion.opening"), spring: 900, scale: 0.5, shader: "reveal" },
            { key: "windows_out", name: Tr.t("umbrielMotion.close"), spring: 1400, scale: 0.8, shader: "reveal" },
            { key: "windows_minimize", name: Tr.t("umbrielMotion.minimize"), spring: 1200, scale: 0.5 },
            { key: "windows_move", name: Tr.t("common.move"), spring: 800, shader: "squash" },
            { key: "windows_resize", name: Tr.t("common.resize"), spring: 900 },
            { key: "windows_opacity", name: Tr.t("umbrielMotion.transparency"), spring: 900 },
            { key: "border", name: Tr.t("umbrielMotion.colorBorders"), spring: 900, shader: "" },
            { key: "dim_unfocused", name: Tr.t("umbrielMotion.focusLost"), dim: 0, shader: "" },
            { key: "dialogs", name: Tr.t("umbrielMotion.chats"), dim: 0.3 },
            { key: "workspaces", name: Tr.t("common.workspaces"), spring: 800, shader: "workspace_wipe" },
            { key: "scratchpad", name: Tr.t("umbrielMotion.dropdowns"), spring: 800, dim: 0.8, shader: "reveal" },
            { key: "layers", name: Tr.t("umbrielMotion.panelsMenu"), shader: "reveal" }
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
            text: Tr.t("umbrielMotion.animationsBlurWithout")
        }
        UmbrielMotionToggle {
            id: animate
            visible: master.current
            source: page.source
            path: transition.section + ".enabled"
            text: Tr.t("umbrielMotion.animateTransition")
            fallback: transition.eventKey !== "layers"
        }
        UmbrielMotionNumber {
            visible: transition.event.dim !== undefined
            source: page.source
            path: transition.section + ".dim"
            title: transition.eventKey === "dim_unfocused" ? Tr.t("umbrielMotion.dimWindow") : Tr.t("common.dimBackground")
            fallback: transition.event.dim ?? 0
            maximum: 100
            percent: true
            decimals: 2
        }
        UmbrielMotionToggle {
            visible: transition.eventKey === "scratchpad"
            source: page.source
            path: "animation.scratchpad.blur"
            text: Tr.t("umbrielMotion.blurBackground")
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
                title: Tr.t("umbrielMotion.transitionEffect")
                visible: transition.event.shader !== undefined && (options.length > 1 || canReset)
                bundled: transition.event.shader === "workspace_wipe" ? [["workspace_wipe", Tr.t("umbrielMotion.workspaceWipe")]]
                    : transition.event.shader === "squash" ? [["squash", Tr.t("umbrielMotion.squash")]]
                    : transition.event.shader === "reveal" ? [["reveal", Tr.t("umbrielMotion.workspaceWipe")]] : []
            }
            PageText {
                visible: shader.visible && shader.bundled.length > 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: shader.workspace ? Tr.t("umbrielMotion.curtainShader")
                    : Tr.t("umbrielMotion.selectionFileFile")
            }
            UmbrielMotionChoices {
                id: style
                visible: shader.workspace || (transition.windowStyle && !shader.current)
                objectName: transition.stylePath
                title: Tr.t("umbrielMotion.animations")
                current: page.source.get(transition.stylePath, shader.workspace ? "slide" : "popin")
                canReset: shader.workspace ? shader.canReset : page.source.has(transition.stylePath)
                options: {
                    if (shader.workspace) {
                        const types = [["slide", Tr.t("common.slide")]];
                        if (shader.current || shader.options.some(item => item[0] === "workspace_wipe"))
                            types.push(["reveal", Tr.t("common.reveal")]);
                        return types;
                    }
                    const values = [["popin", Tr.t("umbrielMotion.popin")], ["zoom", Tr.t("umbrielMotion.zoom")],
                                    ["slide", Tr.t("common.slide")], ["fade", Tr.t("common.damping")]];
                    if (transition.eventKey === "windows_in") values.push(["none", Tr.t("umbrielMotion.none")]);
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
                title: transition.eventKey === "windows_in" ? Tr.t("umbrielMotion.initialSize") : Tr.t("umbrielMotion.size")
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
        heading: Tr.t("common.dragWindows")
        icon: "mouse"
        description: Tr.t("umbrielMotion.windowsPlace")
        UmbrielMotionToggle {
            id: physics
            source: page.source
            path: "animation.windows_drag.physics"
            text: Tr.t("umbrielMotion.motion")
            fallback: false
        }
        Repeater {
            model: physics.current ? [
                ["stiffness", Tr.t("common.stiffness"), 1, 10000, 1, 36, ""],
                ["damping", Tr.t("common.damping"), 1, 100, 0.1, 6.5, ""],
                ["coupling", Tr.t("common.connectPoints"), 0, 10000, 1, 100, ""],
                ["pointer_response", Tr.t("umbrielMotion.pointerResponse"), 0, 10, 0.1, 2, ""],
                ["max_displacement_px", Tr.t("umbrielMotion.maxDisplacementPx"), 1, 4000, 1, 200, Tr.t("umbrielMotion.pixels")],
                ["settle_after_pause_s", Tr.t("umbrielMotion.settleAfterPauseS"), 0.1, 5, 0.01, 0.25, Tr.t("common.seconds")]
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

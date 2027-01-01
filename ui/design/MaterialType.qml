pragma Singleton
import QtQuick

// https://m3.material.io/styles/typography/type-scale-tokens
// Logical pixels at the default text size. Keep the shell's additive size
// preference and preserve each role's leading when the user changes it.
QtObject {
    id: scale
    component Style: QtObject {
        required property int size
        required property int height
        property real tracking: 0
        property int weight: Font.Normal
        property bool heading: false
        readonly property string family: heading ? Tokens.headingFont : Tokens.uiFont
        readonly property int pixelSize: size + Tokens.delta
        readonly property int lineHeight: height + Tokens.delta
        readonly property real letterSpacing: tracking * pixelSize / size
    }
    component Emphasis: Style {
        required property Style base
        size: base.size
        height: base.height
        tracking: base.tracking
        heading: base.heading
        weight: base.weight === Font.Normal ? Font.Medium : Font.Bold
    }

    readonly property Style displayLarge: Style { heading: true; size: 57; height: 64; tracking: -0.25 }
    readonly property Style displayMedium: Style { heading: true; size: 45; height: 52 }
    readonly property Style displaySmall: Style { heading: true; size: 36; height: 44 }
    readonly property Style headlineLarge: Style { heading: true; size: 32; height: 40 }
    readonly property Style headlineMedium: Style { heading: true; size: 28; height: 36 }
    readonly property Style headlineSmall: Style { heading: true; size: 24; height: 32 }
    readonly property Style titleLarge: Style { heading: true; size: 22; height: 28 }
    readonly property Style titleMedium: Style { heading: true; size: 16; height: 24; tracking: 0.15; weight: Font.Medium }
    readonly property Style titleSmall: Style { heading: true; size: 14; height: 20; tracking: 0.1; weight: Font.Medium }
    readonly property Style bodyLarge: Style { size: 16; height: 24; tracking: 0.5 }
    readonly property Style bodyMedium: Style { size: 14; height: 20; tracking: 0.25 }
    readonly property Style bodySmall: Style { size: 12; height: 16; tracking: 0.4 }
    readonly property Style labelLarge: Style { size: 14; height: 20; tracking: 0.1; weight: Font.Medium }
    readonly property Style labelMedium: Style { size: 12; height: 16; tracking: 0.5; weight: Font.Medium }
    readonly property Style labelSmall: Style { size: 11; height: 16; tracking: 0.5; weight: Font.Medium }

    readonly property Style displayLargeEmphasized: Emphasis { base: scale.displayLarge }
    readonly property Style displayMediumEmphasized: Emphasis { base: scale.displayMedium }
    readonly property Style displaySmallEmphasized: Emphasis { base: scale.displaySmall }
    readonly property Style headlineLargeEmphasized: Emphasis { base: scale.headlineLarge }
    readonly property Style headlineMediumEmphasized: Emphasis { base: scale.headlineMedium }
    readonly property Style headlineSmallEmphasized: Emphasis { base: scale.headlineSmall }
    readonly property Style titleLargeEmphasized: Emphasis { base: scale.titleLarge }
    readonly property Style titleMediumEmphasized: Emphasis { base: scale.titleMedium }
    readonly property Style titleSmallEmphasized: Emphasis { base: scale.titleSmall }
    readonly property Style bodyLargeEmphasized: Emphasis { base: scale.bodyLarge }
    readonly property Style bodyMediumEmphasized: Emphasis { base: scale.bodyMedium }
    readonly property Style bodySmallEmphasized: Emphasis { base: scale.bodySmall }
    readonly property Style labelLargeEmphasized: Emphasis { base: scale.labelLarge }
    readonly property Style labelMediumEmphasized: Emphasis { base: scale.labelMedium }
    readonly property Style labelSmallEmphasized: Emphasis { base: scale.labelSmall }

    function fontFor(style: Style): font {
        return Qt.font({family: style.family, pixelSize: style.pixelSize,
                       weight: style.weight, letterSpacing: style.letterSpacing});
    }
}

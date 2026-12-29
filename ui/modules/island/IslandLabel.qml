// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
import QtQuick
import "../../design"

Text {
    color: Tokens.text

    font.family: Tokens.uiFont
    font.pixelSize: Tokens.label
    font.weight: Font.Medium
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    lineHeight: 1.25
}

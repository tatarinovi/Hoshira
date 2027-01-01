// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
import QtQuick
import "../../design"

Rectangle {
    antialiasing: true
    radius: Tokens.expressive ? Tokens.corner(20) : Tokens.radius
    color: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.hover, 0.35)
}

// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
import QtQuick
import "../../design"

Rectangle {
    antialiasing: true
    radius: Tokens.radius
    color: Qt.alpha(Tokens.hover, 0.35)
}

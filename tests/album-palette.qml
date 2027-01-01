pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "design"
import "modules/desktop"

ShellRoot {
    Window {
        width: 120
        height: 120
        visible: true
        AlbumPalette { id: artwork }
        WidgetBoard {
            id: board
            anchors.fill: parent
            clock: null
            weather: null
            media: ({player:{trackArtUrl: Qt.resolvedUrl("duo.svg")}})
            items: []
        }
        TestCase {
            id: test
            when: false
            Timer {
                running: true
                interval: 200
                onTriggered: {
                    try { test.runChecks(); }
                    catch (e) { console.error(e.stack); Qt.exit(1); }
                }
            }
            function runChecks() {
                compare(artwork.accent, Tokens.accent);
                compare(artwork.secondary, Tokens.secondaryAccent);
                const loader = artwork.children[0];
                verify(!loader.item);
                let changes = 0;
                artwork.accentChanged.connect(() => ++changes);
                artwork.picture = "file://" + Quickshell.env("HOME") + "/ui/duo.svg";
                tryVerify(() => loader.item.sampled.toString().length > 0);
                wait(Tokens.effectSlow + 100);
                verify(artwork.accent.r > artwork.accent.b);
                verify(artwork.secondary.b > artwork.secondary.r);
                verify(changes > (Tokens.reducedMotion ? 0 : 1));
                let paints = 0;
                loader.item.paint.connect(() => ++paints);
                artwork.picture = "file://" + Quickshell.env("HOME") + "/ui/duo.svg";
                wait(150);
                compare(paints, 0);
                Tokens.prefs = {motion:0};
                artwork.picture = Qt.resolvedUrl("grey.svg");
                tryCompare(artwork, "accent", Tokens.accent);
                compare(artwork.secondary, Tokens.secondaryAccent);
                artwork.picture = "file://" + Quickshell.env("HOME") + "/ui/duo.svg";
                artwork.picture = Qt.resolvedUrl("green.svg");
                tryVerify(() => artwork.accent.g > artwork.accent.b && artwork.accent.g > artwork.accent.r
                    && artwork.accent !== Tokens.accent);
                compare(artwork.secondary, Tokens.secondaryAccent);
                artwork.picture = "";
                verify(!loader.item);
                compare(artwork.accent, Tokens.accent);
                compare(artwork.secondary, Tokens.secondaryAccent);
                const card = {kind:"note", x:0, y:0, text:"", width:200, height:120, opacity:90};
                board.items = [card];
                compare(board.albumAccent, Tokens.accent);
                board.items = [Object.assign({}, card, {kind:"visualizer", spectrum_color:"cover"})];
                tryVerify(() => board.albumAccent.r > board.albumAccent.b && board.albumAccent !== Tokens.accent);
                const spectrum = findChild(board, "audioVisualizer");
                verify(!!spectrum);
                compare(spectrum.ramp[0], board.albumAccent);
                compare(spectrum.ramp[7], board.albumSecondary);
                board.items = [Object.assign({}, card, {kind:"visualizer", widget_color:"#e53296", spectrum_color:"mono"})];
                compare(board.albumAccent, Tokens.accent);
                verify(spectrum.ramp.every(c => c.toString() === "#e53296"));
                board.items = [Object.assign({}, card, {kind:"visualizer", spectrum_color:"hue"})];
                compare(new Set(spectrum.ramp.map(c => c.toString())).size, 8);
                board.items = [Object.assign({}, card, {kind:"visualizer", spectrum_color:"theme"})];
                compare(spectrum.ramp[0], Tokens.accent);
                compare(spectrum.ramp[7], Tokens.secondaryAccent);
                console.log("ALBUM_PALETTE_PASS");
                Qt.exit(0);
            }
        }
    }
}

import QtQuick
import Quickshell
import QtTest
import "services"
import "design"
import "settings"

ShellRoot {
    CoreLink { id: core }
    CoreLink { id: second }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    Binding { target: Tokens; property: "fonts"; value: core.fonts }
    WallpaperPalette { id: colors; source: Qt.resolvedUrl("assets/dusk.png") }
    Binding { target: Tokens; property: "wallpaperTint"; value: colors.shade }
    Binding { target: Tokens; property: "wallpaperAccent"; value: colors.highlight }
    Binding { target: Tokens; property: "wallpaperSecondary"; value: colors.secondary }
    Window {
        visible: true
        width: 690
        height: 1700
        color: Tokens.panel
        StylePage { id: page; width: parent.width; link: core }
        Timer { interval: 100; running: true; onTriggered: test.exercise() }
        TestCase {
            id: test
            when: false
            function find(root, text) {
                if (!root.visible) return null;
                if (root.text === text && root.click) return root;
                for (const child of root.children) {
                    const result = find(child, text);
                    if (result) return result;
                }
                return null;
            }
            function contrast(a, b) {
                const x = Tokens.brightness(a);
                const y = Tokens.brightness(b);
                return (Math.max(x,y)+0.05)/(Math.min(x,y)+0.05);
            }
            function checkColors() {
                for (const bg of [Tokens.panel, Tokens.tint, Tokens.panelSelection, Tokens.selected]) {
                    for (const ink of [Tokens.text, Tokens.muted, Tokens.accent, Tokens.secondaryAccent])
                        if (contrast(ink, bg) < 4.5) throw Error(ink + " / " + bg + ": " + contrast(ink,bg));
                }
                verify(contrast(Tokens.accentInk,Tokens.badge) >= 4.5);
                verify(contrast(Tokens.warning,Tokens.panel) >= 4.5);
                verify(Math.abs(Tokens.glass.a - Tokens.surfaceOpacity/100) < 0.003);
            }
            function exercise() {
                try { runChecks(); } catch (e) { console.error(e.message, e.stack); Qt.exit(1); }
            }
            function runChecks() {
                tryCompare(core, "ready", true);
                tryCompare(second, "ready", true);
                tryVerify(() => colors.colors.length > 0);
                for (const key of ["ui", "heading", "numbers", "mono"])
                    verify(findChild(page, "fontSample-" + key).visible);
                compare(Tokens.monoFont, "monospace");
                find(page,"Компактное").click();
                tryVerify(() => second.fonts.ui === "Inter" && second.fonts.heading === "Onest");
                findChild(page, "fontChoice-mono").click();
                const list = findChild(page, "fontList");
                tryVerify(() => list.visible && list.itemAtIndex(0));
                compare(list.itemAtIndex(0).text, "Системный");
                if (list.count > 1) {
                    tryVerify(() => !!list.itemAtIndex(1));
                    const family = list.itemAtIndex(1).text;
                    list.itemAtIndex(1).click();
                    tryVerify(() => Tokens.monoFont === family && second.fonts.mono === family);
                    compare(findChild(page, "fontSample-mono").font.family, family);
                } else list.itemAtIndex(0).click();
                find(page,"Sorae").click();
                tryVerify(() => second.fonts.ui === "Onest" && second.fonts.mono === null && Tokens.monoFont === "monospace");
                const dark = [Tokens.accent, Tokens.tint, Tokens.panel, Tokens.text].map(c => c.toString());
                mouseClick(find(page,"Светлая"));
                tryVerify(() => Tokens.light && second.preferences.theme === "light");
                checkColors();
                mouseClick(find(page,"Восстановить оформление по умолчанию"));
                tryVerify(() => !Tokens.light);
                mouseClick(find(page,"Светлая"));
                tryVerify(() => Tokens.light);
                mouseClick(find(page,"Из обоев"));
                tryVerify(() => core.preferences.auto_accent && core.preferences.auto_tint);
                compare(Tokens.sourceTint, colors.shade);
                compare(Tokens.sourceAccent, colors.highlight);
                checkColors();
                mouseClick(find(page,"Вручную"));
                tryVerify(() => !core.preferences.auto_accent);
                for (const hex of ["#ffff00", "#00ff00", "#0000ff", "#000000", "#ffffff", "#ff00ff", "#8bd3ff"]) {
                    core.send({v:1, op:"set", key:"preferences", value:{accent:hex,tint:hex}});
                    tryVerify(() => core.preferences.accent === hex);
                    checkColors();
                }
                mouseClick(find(page,"Тёмная"));
                tryVerify(() => !Tokens.light && second.preferences.theme === "dark");
                compare(Tokens.accent.toString(),"#8bd3ff");
                mouseClick(find(page,"Восстановить оформление по умолчанию"));
                tryVerify(() => core.preferences.accent === dark[0]);
                compare([Tokens.accent, Tokens.tint, Tokens.panel, Tokens.text].map(c=>c.toString()), dark);
                console.log("THEME_PASS");
                Qt.quit();
            }
        }
    }
}

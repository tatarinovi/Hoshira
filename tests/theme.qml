import QtQuick
import Quickshell
import QtTest
import "services"
import "design"
import "settings"
import "design/Tone.js" as Tone

ShellRoot {
    id: suite
    property string primary: "A"
    CoreLink { id: core }
    Binding { target: Tokens; property: "wallpaperLuma"; value: Tone.average(core.luminanceMaps[suite.primary], 0, 0, 1, 1) }
    ConfigObserver { id: second }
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
        Hint { id: hint; showing: false; text: "Проверка" }
        StylePage { id: page; width: parent.width; link: core; themeWave: wave }
        ThemeWave {
            id: wave
            contentSurface: page
            onApply: patch => core.send({v:1, op:"set", key:"preferences", value:patch})
        }
        Image {
            id: stripe; source: Qt.resolvedUrl("stripe.ppm"); width: 160; height: 20
            visible: false; fillMode: Image.PreserveAspectCrop
        }
        Image {
            id: cropped; source: stripe.source; width: 20; height: 20
            visible: false; fillMode: Image.PreserveAspectCrop
        }
        OutputLight { id: left; link: core; frame: stripe; outputName: "A"; editing: false }
        OutputLight { id: right; link: core; frame: cropped; outputName: "B"; editing: false }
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
                // Check the rendered selection, including the translucent dark-theme overlay.
                const selected = Qt.tint(Tokens.sidebar, Tokens.panelSelection);
                for (const bg of [Tokens.panel, Tokens.tint, selected, Qt.tint(Tokens.panel, Tokens.selected)]) {
                    const inks = [Tokens.text, Tokens.fgAccent, Tokens.onSelectionSecondary];
                    if (Tokens.light || Qt.colorEqual(bg, Tokens.panel) || Qt.colorEqual(bg, Tokens.tint))
                        inks.push(Tokens.muted, Tokens.accent, Tokens.secondaryAccent);
                    for (const ink of inks)
                        if (contrast(ink, bg) < 4.5) throw Error(ink + " / " + bg + ": " + contrast(ink,bg));
                    verify(contrast(Tokens.focusRing, bg) >= 3);
                }
                verify(contrast(Tokens.accentInk,Tokens.badge) >= 4.5);
                verify(contrast(Tokens.warning,Tokens.panel) >= 4.5);
                verify(Math.abs(Tokens.glass.a - Tokens.surfaceOpacity/100) < 0.003);
            }
            function exercise() {
                try { runChecks(); } catch (e) { console.error(e.message, e.stack); Qt.exit(1); }
            }
            function automaticTheme() {
                page.part = 0;
                verify(!left.active && !right.active);
                right.editing = true;
                tryVerify(() => core.luminanceMaps.B?.length === 2304);
                verify(!left.active);
                right.editing = false;
                tryVerify(() => !core.luminanceMaps.B);
                find(page,"По времени").click();
                tryVerify(() => second.preferences.theme_mode === "schedule");
                for (const [minute,light] of [[479,false],[480,true],[1169,true],[1170,false]]) {
                    Tokens.minuteOfDay = minute;
                    compare(Tokens.light,light);
                    compare(JSON.parse(core.integrations.colors).light,light);
                }
                const lightTime = findChild(page,"light_start");
                for (const bad of ["19:30","25:01","1"]) {
                    lightTime.text = bad;
                    verify(!lightTime.valid);
                    lightTime.editingFinished();
                    compare(lightTime.text, "08:00");
                }
                for (const [field,value,minute] of [["light_start","21:00",1260],["dark_start","06:00",360]]) {
                    const input = findChild(page,field);
                    verify(input.visible);
                    input.text = value;
                    input.editingFinished();
                    tryVerify(() => second.preferences[field] === minute);
                }
                for (const [minute,light] of [[359,true],[360,false],[1259,false],[1260,true]]) {
                    Tokens.minuteOfDay = minute;
                    compare(Tokens.light,light);
                }
                find(page,"По яркости обоев").click();
                tryVerify(() => second.preferences.theme_mode === "wallpaper");
                tryVerify(() => core.luminanceMaps.A?.length && core.luminanceMaps.B?.length);
                verify(Tokens.wallpaperLuma > 0.65 && Tokens.light);
                suite.primary = "B";
                verify(Tokens.wallpaperLuma < 0.15 && !Tokens.light);
                cropped.width = stripe.width;
                tryVerify(() => Tokens.wallpaperLuma > 0.65 && Tokens.light);
                suite.primary = "absent";
                compare(Tokens.wallpaperLuma, -1);
                compare(Tokens.light, core.preferences.theme === "light");
                suite.primary = "A";
                find(page,"Фиксированная").click();
                tryVerify(() => second.preferences.theme_mode === "manual");
                tryVerify(() => !Object.keys(core.luminanceMaps).length);
                find(page,"Восстановить оформление по умолчанию").click();
                tryVerify(() => core.preferences.light_start === 480 && core.preferences.dark_start === 1170);
                console.log("AUTO_THEME_PASS");
            }
            function runChecks() {
                tryCompare(core, "ready", true);
                tryCompare(second, "ready", true);
                tryVerify(() => colors.colors.length > 0);
                page.part = 1;
                for (const key of ["ui", "heading", "numbers", "mono"])
                    verify(findChild(page, "fontSample-" + key).visible);
                compare(Tokens.monoFont, "monospace");
                find(page,"Material").click();
                tryVerify(() => second.fonts.ui === "Roboto" && second.fonts.heading === "Roboto"
                    && second.fonts.numbers === "Roboto" && second.fonts.mono === "Roboto Mono");
                tryCompare(Tokens, "monoFont", "Roboto Mono");
                for (const role of ["uiFont", "headingFont", "numberFont"])
                    compare(Tokens[role], "Roboto");
                verify(!Tokens.expressive);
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
                find(page,"Hoshira").click();
                tryVerify(() => second.fonts.ui === "Onest" && second.fonts.mono === null && Tokens.monoFont === "monospace");
                const dark = [Tokens.accent, Tokens.tint, Tokens.panel, Tokens.text].map(c => c.toString());
                page.part = 0;
                wait(50);
                const darkChoice = find(page,"Тёмная");
                const lightChoice = find(page,"Светлая");
                compare(darkChoice.Accessible.role, Accessible.RadioButton);
                verify(darkChoice.Accessible.checked && darkChoice.Accessible.checkable && !lightChoice.Accessible.checked);
                mouseClick(lightChoice);
                tryVerify(() => Tokens.light && second.preferences.theme === "light");
                verify(!darkChoice.Accessible.checked && lightChoice.Accessible.checked);
                verify(!wave.active && !wave.item); // Software rendering uses no texture.
                checkColors();
                mouseClick(find(page,"Восстановить оформление по умолчанию"));
                tryVerify(() => !Tokens.light);
                page.part = 0;
                wait(50);
                mouseClick(find(page,"Светлая"));
                tryVerify(() => Tokens.light);
                wait(50);
                mouseClick(find(page,"Из обоев"));
                tryVerify(() => core.preferences.auto_accent && core.preferences.auto_tint);
                compare(Tokens.sourceTint, colors.shade);
                compare(Tokens.sourceAccent, colors.highlight);
                checkColors();
                mouseClick(find(page,"Material"));
                tryVerify(() => Tokens.expressive && second.preferences.component_style === "expressive");
                const inactiveChoice = find(page, "Line");
                verify(!inactiveChoice.selected);
                compare(inactiveChoice.leftPadding, inactiveChoice.rightPadding);
                compare(inactiveChoice.leadingGlyph, "");
                compare(find(page, "Dynamic").leadingGlyph, "check");
                const bar = findChild(page, "styleLinePreview");
                const island = findChild(page, "styleIslandPreview");
                verify(island.visible && !bar.item);
                mouseClick(inactiveChoice);
                tryVerify(() => !!bar.item && !island.visible);
                compare(bar.item.height, Tokens.lineHeight);
                compare(bar.item.width, page.width);
                mouseClick(find(page, "Dynamic"));
                tryVerify(() => island.visible && !bar.item);
                mouseClick(find(page,"У края"));
                tryVerify(() => Tokens.edgeAttached && second.preferences.edge_attached && Tokens.edgeGap === 0);
                compare(Tokens.gap, 8);
                verify(!findChild(page,"glass-lens").visible);
                mouseClick(find(page,"Hoshira"));
                tryVerify(() => !Tokens.expressive && Tokens.edgeAttached);
                for (const material of ["frost", "lens", "prism", "glow", "classic", "lens"]) {
                    const choice = findChild(page, "glass-" + material);
                    mouseClick(choice);
                    tryVerify(() => second.preferences.glass_material === material
                        && Tokens.glassMaterial === material && choice.selected);
                    compare(Tokens.sourceTint, colors.shade);
                    verify(core.preferences.auto_tint && core.preferences.auto_accent);
                }
                mouseClick(find(page,"Material"));
                tryVerify(() => Tokens.expressive && Tokens.edgeAttached);
                compare(core.preferences.glass_material, "lens");
                compare(Tokens.glassMaterial, "classic");
                for (const light of [true, false, true]) {
                    if (Tokens.light !== light)
                        mouseClick(find(page, light ? "Светлая" : "Тёмная"));
                    tryVerify(() => Tokens.light === light);
                    compare(hint.background.color, Tokens.surfaceHigh);
                    compare(hint.contentItem.color, Tokens.text);
                    verify((Tokens.brightness(hint.background.color) > .5) === light);
                    verify(contrast(hint.contentItem.color, hint.background.color) >= 4.5);
                }
                for (const fill of [Tokens.panel, Tokens.glass, Tokens.surface, Tokens.surfaceHigh,
                        Tokens.surfaceLow, Tokens.surfaceHighest, Tokens.selected, Tokens.panelSelection])
                    compare(fill.a, 1);
                verify(contrast(Tokens.primaryContainerInk, Tokens.primaryContainer) >= 4.5);
                verify(contrast(Tokens.secondaryContainerInk, Tokens.secondaryContainer) >= 4.5);
                verify(contrast(Tokens.tertiaryContainerInk, Tokens.tertiaryContainer) >= 4.5);
                verify(contrast(Tokens.errorContainerInk, Tokens.errorContainer) >= 4.5);
                verify(contrast(Tokens.inverseInk, Tokens.inverseSurface) >= 4.5);
                verify(contrast(Tokens.accentInk, Tokens.accent) >= 4.5);
                mouseClick(find(page,"Hoshira"));
                tryVerify(() => !Tokens.expressive && Tokens.glassMaterial === "lens");
                mouseClick(find(page,"Вручную"));
                tryVerify(() => !core.preferences.auto_accent);
                const extremes = ["#ffff00", "#00ff00", "#0000ff", "#000000", "#ffffff", "#ff00ff", "#8bd3ff"];
                for (const hex of extremes) {
                    core.send({v:1, op:"set", key:"preferences", value:{accent:hex,tint:hex}});
                    tryVerify(() => core.preferences.accent === hex);
                    checkColors();
                }
                page.part = 0;
                wait(50);
                mouseClick(find(page,"Тёмная"));
                tryVerify(() => !Tokens.light && second.preferences.theme === "dark");
                compare(Tokens.accent.toString(),"#8bd3ff");
                for (const hex of extremes) {
                    const tint = hex === "#000000" ? "#242d3b" : "#ffffff";
                    core.send({v:1, op:"set", key:"preferences", value:{accent:hex,tint}});
                    tryVerify(() => Tokens.sourceAccent.toString() === hex && Tokens.sourceTint.toString() === tint);
                    checkColors();
                }
                mouseClick(find(page,"Восстановить оформление по умолчанию"));
                tryVerify(() => core.preferences.accent === dark[0]);
                tryCompare(Tokens, "glassMaterial", "classic");
                compare([Tokens.accent, Tokens.tint, Tokens.panel, Tokens.text].map(c=>c.toString()), dark);
                verify(!Tokens.expressive && !Tokens.edgeAttached && Tokens.edgeGap === Tokens.gap);
                const reset = () => find(page,"Восстановить оформление по умолчанию");
                verify(!reset());
                findChild(page,"glass-prism").click();
                tryVerify(() => Tokens.glassMaterial === "prism" && !!reset());
                verify(!reset().Accessible.checkable);
                reset().click();
                tryVerify(() => Tokens.glassMaterial === "classic" && !reset());
                const hexField = findChild(page,"hex-accent");
                for (const radius of [0,12,20]) {
                    core.send({v:1, op:"set", key:"preferences", value:{radius,text_size:17}});
                    tryVerify(() => Tokens.radius === radius && Tokens.body === 17);
                    wait(50);
                    compare(Tokens.corner(18), radius * 1.5);
                    compare(hexField.leftPadding, 12);
                    compare(hexField.rightPadding, 12);
                    verify(hexField.width - hexField.leftPadding - hexField.rightPadding > hexField.contentWidth);
                }
                reset().click();
                tryVerify(() => Tokens.body === 14 && !reset());
                automaticTheme();
                console.log("THEME_PASS");
                Qt.quit();
            }
        }
    }
}

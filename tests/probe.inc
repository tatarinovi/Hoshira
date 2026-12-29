            readonly property string report: "VIEW " + panel.displayName + " " + online + " " + panel.link.showSeconds + " " + timeText.length
            onReportChanged: console.log(report)
            Test.TestEvent { id: pointerTest }
            IpcHandler {
                function scrollSpeaker(delta: int): void {
                    const icon = statusSlots.itemAt(Layout.icons.indexOf("sound")).item;
                    pointerTest.mouseWheel(icon,icon.width/2,icon.height/2,Qt.NoButton,Qt.NoModifier,0,delta,-1);
                }
                target: panel.displayName + "-" + panel.edge + panel.clockIndex
                function expand(): void { capsule.testHover = true }
                function collapse(): void { capsule.testHover = false }
                function focusOutput(name: string): void {
                    panel.link.desktop = {workspaces: ["Virtual-0", "Virtual-1"].map(output => ({
                        output, active: true, focused: output === name
                    })), windows: []};
                }
                function logicalSize(): string { return panel.display?.width + "x" + panel.displayHeight }
                function typefaces(): string { return [Tokens.uiFont, Tokens.headingFont, Tokens.numberFont].join("|") }
                function colors(): string {return Tokens.accent.toString() + "|" + Tokens.tint.toString()}
                function glassAlpha(): int { return Math.round(capsule.backdrop.tint.a*100) }
                function glassMaterial(): string { return [capsule.backdrop.material, transport.material, lyricClock.material].join("|") }
                function preferredOutput(): string {return panel.link.preferences.primary_output ?? ""}
                function launcherOutput(): string { return panel.launcher.output || "closed" }
                function trayCount(): int {return panel.tray.items.length}
                function audio(): string { return [panel.islandMedia.available,panel.islandMedia.muted,Math.round(panel.islandMedia.volume*100)].join(":") }
                function mute(): void { panel.islandMedia.toggleMuted() }
                function volume(): void { panel.islandMedia.setVolume(0.42) }
                function lyricState(): string { return [capsule.showingLyrics,panel.islandMedia.currentLine,lyricClock.visible].join(":") }
                function pausedTitle(): string { return [capsule.heldTitle,capsule.lyricReveal,transport.showing].join(":") }
                function lyricLayout(): string {return [capsule.width,islandLoader.x,lyricClock.visible,lyricClock.x,transport.x].join(":")}
                function highlight(): string {return String(panel.islandMedia.lineProgress)}
                function mediaState(): string { return [capsule.track,panel.islandMedia.controlsVisible].join(":") }
                function control(name: string): void {
                    for (const row of transport.children) {
                        const button = row.children.find(b => b.objectName === "compactMedia_" + name);
                        if (button) { button.click(); return; }
                    }
                    throw Error("Missing transport button: " + name);
                }
            }
            readonly property string placement: "CLOCK " + panel.displayName + " " + panel.edge + panel.clockIndex
            onPlacementChanged: console.log(placement)
            onProgressChanged: if (progress === 1 || progress === 0) console.log("ISLAND",panel.displayName,progress,width,height)

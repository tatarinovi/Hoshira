    IpcHandler {
        target: "panel-" + panel.displayName + (panel.top ? "-top" : "-bottom")
        function lineLauncher(): bool { return panel.line && panel.searching && !!panel.island?.launcherView; }
        function lineState(): string {
            if (!panel.line) return panel.hasIsland ? "dynamic" : "loading";
            if (linePopup.opened && linePopup.view) return linePopup.section;
            return !linePopup.visible && !linePopup.view && startSlot.item && clockSlot.item && playerSlot.item
                && !panel.island && !panel.capsules && bar.height === Tokens.lineHeight ? "ready" : "loading";
        }
        function lineBusy(): bool { return !!eventsSlot.item; }
        function lineOpen(key: string): void {
            if (key === "start") startSlot.item.click();
            if (key === "clock") clockSlot.item.click();
            if (key === "weather") weatherSlot.item.click();
            if (key === "activities") eventsSlot.item.click();
            if (key === "player") playerSlot.item.openRequested();
            if (key === "close") linePopup.close();
        }
        function maskAligned(): bool {
            const menu = panel.trayMenu;
            if (!menu?.opened || !menu.background) return false;
            const rect = menu.background.mapToItem(bar.parent, 0, 0, menu.background.width, menu.background.height);
            const inset = panel.capsules ? Tokens.gap : 0;
            const gap = panel.top ? rect.y - (bar.y + bar.height - inset)
                                  : bar.y + inset - (rect.y + rect.height);
            return Math.abs(gap - Tokens.gap) < 1 &&
                rect.x >= 0 && rect.x + rect.width <= bar.width &&
                Math.abs(popupMask.x - rect.x) < 1 && Math.abs(popupMask.y - rect.y) < 1 &&
                Math.abs(popupMask.width - rect.width) < 1 && Math.abs(popupMask.height - rect.height) < 1;
        }
        function visibleIcons():string {return panel.slots.reduce((a,b)=>a.concat(b),[]).filter(key=>Layout.icons.includes(key)).map(key=>panel.statusRows[key].icon).join(",")+"@"+control.item.children[0].height}
        function summary(): string {return panel.indicators.rows.map(row=>row.title+"="+row.value).join("|")}
        function openSettings(): void {center.controls.testOpenSettings()}
        function modeRow():bool {return center.controls.testModeRow()}
        function gameMode(toggle:bool):void {center.controls.testGameMode(toggle)}
        function nightLight(toggle:bool):void {center.controls.testNightLight(toggle)}
        function history(): void {center.controls.testHistory()}
        function dismissArchived():void {const key=panel.link.notices.find(item=>item.summary==="Тихое уведомление")?.key; if(key && !panel.indicators.notices.live[key]) panel.indicators.notices.dismiss(key)}
        function keyboardMenu():void {language.item.click()}
        function keyboardChoose(index:int):void {languages.choose(index)}
        function keyboardSettings():void {languages.settings()}
        function keyboardVisible():bool {return language.active}
        function details(): void {control.trigger()}
        function shortcut(icon:string):void {statusSlots.itemAt(Layout.icons.indexOf(icon)).item.trigger()}
        function audioStreams():string {
            const media = panel.indicators.media;
            return JSON.stringify({users:media.microphoneUsers, groups:media.playbackGroups.map(g=>[g.name,g.nodes.length,Math.round(media.groupVolume(g)*100)])});
        }
        function adjustGroup():void {const m=panel.indicators.media;m.setGroupVolume(m.playbackGroups[0],0.35)}
        function loadPage():void {center.controls.activateLoad()}
        function fitsPage():bool {return center.opened && center.controls.testFits()}
        function loadReady():bool {return center.controls.page===6 && panel.link.samples.length>1}
        function page(index:int):void {center.controls.page=index}
        function currentPage():int {return center.visible ? center.controls.page : -1}
        function inboxOpen():bool {return inbox.visible && !center.visible}
        function gameIcon():bool {return game.visible && !!game.item && game.width > 0}
        function banner():string {return panel.indicators.notices.banner}
        function action():void {const n=panel.indicators.notices; const key=n.link.notices[0].key; n.invoke(key,n.live[key].notice.actions[0])}
        function mic():void {panel.indicators.media.toggleInput()}
        function dismiss(): void {inbox.close(); center.close()}
        function islandCentered(): bool {
            return islandLoader.status === Loader.Ready && islandLoader.width > 0
                && Math.abs(islandLoader.x + islandLoader.width / 2 - bar.width / 2) <= 1;
        }
        function modules(): string {
            const names = {workspaces:desktops, tasks:windows, tray:trayLoader, control:control, notifications:notices, island:islandLoader};
            const list = Object.keys(names).filter(k=>names[k].active).sort((a,b)=>names[a].x-names[b].x);
            let edge = 0;
            for (const key of list) {
                const item = names[key];
                if (!item.item || item.x < edge || item.width <= 0 || item.x + item.width > bar.width) return "overlap-"+key;
                edge = item.x + item.width;
            }
            return list.join(",");
        }
    }

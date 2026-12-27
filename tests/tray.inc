    IpcHandler {
        target: strip.outputName==="winit" ? "trayTest" : "trayTest-"+strip.outputName
        function state(): string { return strip.entries.length + "/" + strip.service.items.length }
        function expand(): void { reveal.click() }
        function menu(): void { icons.itemAtIndex(0).dispatch(Qt.RightButton) }
        function interact(): void {
            const tile = icons.itemAtIndex(0)
            tile.dispatch(Qt.LeftButton)
            tile.dispatch(Qt.MiddleButton)
            strip.service.scroll(tile.modelData,Qt.point(0,120))
        }
    }

    IpcHandler {
        target: strip.kind
        function click(id: string): void {
            const index = strip.entries.findIndex(e => e.id === id)
            testEntries.itemAt(index).click()
        }
    }

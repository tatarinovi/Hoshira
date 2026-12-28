    IpcHandler {
        target: "searchTest"
        function search(text: string): string {
            query.text = text
            if (launcher.service.pending) return "pending"
            return query.activeFocus + ":" + launcher.results.length
        }
        function recent(): void { mode.click() }
        function first(): string { return launcher.service.pending ? "pending" : (launcher.results[0]?.entry.id ?? "empty") }
        function submitGtk(): void {
            launcher.service.scopes = false
            launcher.service.gtkLaunch = true
            query.accepted()
        }
        function submit(): void { query.accepted() }
    }

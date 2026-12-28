    // Synthetic cast metadata only. Exercise the real two-screen policy without recording.
    IpcHandler {
        target: "privacyTest"
        function scope(output: string, count: int): string {
            root.desktop = count < 0 ? null : {active_casts: count, casts_ready: true, cast_output: output};
            return ["Virtual-0", "Virtual-1"].map(name => {
                const fields = ["calendar", "notes", "notifications", "clipboard", "naomi"];
                const masked = root.privateOn(name);
                if (fields.some(f => root.conceals(f, name) !== masked)) return "?";
                if ((root.visibleCalendar(name) === null) !== masked) return "?";
                return masked ? "x" : "o";
            }).join("");
        }
    }

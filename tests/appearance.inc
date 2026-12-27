    IpcHandler {
        target: "appearanceTest"
        enabled: appearance.visible
        function filter(): void { appearance.editing = "heading"; search.text = "Inter" }
        function choose(): bool {
            for (let i = 0; i < list.count; ++i) {
                const button = list.itemAtIndex(i);
                if (button && button.modelData === "Inter") {
                    button.click();
                    return true;
                }
            }
            return false;
        }
    }

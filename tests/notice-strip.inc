    IpcHandler {
        target: "noticeTest"
        function available(): bool { return root.service.own && root.visible }
        function open(): void { bell.click() }
    }

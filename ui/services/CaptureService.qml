pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import "../design"

Scope {
    id: service
    required property string executable
    property string status: ""
    property string savedPath: ""
    readonly property bool compressing: compressor.running
    signal compressionResult(string message)

    function compress(path: string, limit: int): void {
        if (compressing || !path || !executable) return;
        compressor.command = [executable, "capture", "compress", path, String(limit)];
        compressor.running = true;
    }
    Process {
        id: compressor
        stdout: StdioCollector { id: report }
        onExited: {
            let message;
            try {
                const reply = JSON.parse(report.text);
                message = !reply.ok ? reply.error.message : reply.event === "fits"
                    ? Tr.t("captureService.limit")
                    : Tr.t("captureService.copyPrefix") + reply.path.split("/").pop();
            } catch (_) {
                message = Tr.t("captureService.failedCreate");
            }
            service.compressionResult(message);
        }
    }
    property bool warning: false
    property bool recording: false
    property bool stopping: false
    readonly property bool busy: wait.running || process.running
    property int seconds: 0
    readonly property string timerText: String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0")
    signal dismiss()
    signal failed()
    signal copyResult(bool success)
    property bool copyRequested:false
    property string queued:""
    property int countdown: 0
    function audioMode(mic: bool, system: bool): string {
        return mic ? (system ? "both" : "mic") : (system ? "system" : "silent");
    }
    function finishImage(path:string,copy:bool):void {
        copyRequested=copy;
        savedPath=path;
        status=Tr.t("captureService.screenshot");
        if(copy){
            queued=path;
            if(imageOwner.running)imageOwner.stdinEnabled=false;
            else claimImage();
        }
    }
    function startRegion(video:bool,output:string,bounds:var,pointer:bool,copyImage:bool,delay:int,mic=false,system=false):void {
        if(busy || !executable || !output)return;
        copyRequested=!video && copyImage;
        prepare([executable,"capture",video?"record-region":"shot-region",output,String(pointer),...bounds.map(v=>String(Math.round(v))),...(video?[audioMode(mic,system)]:[])],delay);
    }

    function startWindow(nativeId: string): void {
        if (busy || !executable || !nativeId) return;
        copyRequested = true;
        prepare([executable, "capture", "shot", "window", "false", nativeId], 0);
    }
    function start(video: bool, target: string, pointer: bool, delay: int,mic=false,system=false): void {
        if (busy || !executable || !target) return;
        copyRequested=false;
        prepare([executable,"capture",video?"record":"shot",target,String(pointer),...(video?[audioMode(mic,system)]:[])],delay);
    }
    function prepare(command:var,delay:int):void {
        savedPath = "";
        warning = false;
        stopping = false;
        seconds = 0;
        status = Tr.t("captureService.prepare");
        process.command = command;
        // Let the surface disappear before asking the compositor for its focused window.
        countdown = delay;
        wait.interval = delay ? 1000 : Math.max(260, Tokens.islandMotion + 90);
        wait.start();
        dismiss();
    }
    function stop(): void {
        if (wait.running) {
            wait.stop();
            countdown = 0;
            status = Tr.t("captureService.capture");
        } else if (process.running && !stopping) {
            stopping = true;
            status = Tr.t("common.saving");
            process.write("stop\n");
        }
    }
    function problem(message: string): void {
        recording = false;
        warning = true;
        status = message;
        failed();
    }

    Timer {
        id: wait
        onTriggered: {
            if (service.countdown > 0) {
                service.countdown--;
                if (service.countdown === 0) interval = 220;
                restart();
            } else process.running = true;
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: service.recording
        onTriggered: service.seconds++
    }
    Process {
        id: process
        stdinEnabled: true
        stdout: SplitParser {
            onRead: data => {
                let response;
                try {
                    response = JSON.parse(data);
                } catch (e) {
                    service.problem(Tr.t("captureService.failedReadReplyServices"));
                    return;
                }
                if (!response.ok) {
                    service.problem(response.error.message);
                } else if (response.event === "recording") {
                    service.recording = true;
                    service.status = Tr.t("common.recordingActive");
                } else if (response.event === "saved") {
                    service.recording = false;
                    if(response.path.endsWith(".png")) service.finishImage(response.path,service.copyRequested);
                    else {
                        service.savedPath=response.path;
                        service.status=Tr.t("captureService.videoSaved");
                    }
                } else if (response.event === "requested") {
                    service.status = response.target === "area" ? Tr.t("captureService.selectionAreaNiri") : Tr.t("captureService.niri");
                }
            }
        }
        onExited: code => {
            service.recording = false;
            service.stopping = false;
            if (code !== 0 && !service.warning)
                service.problem(Tr.t("captureService.captureCheckConnectionNiri"));
        }
    }
    function claimImage():void {
        imageOwner.command=[executable,"clipboard","image",queued];
        queued="";
        imageOwner.reported=false;
        imageOwner.stdinEnabled=true;
        imageOwner.running=true;
    }
    Process {
        id:imageOwner
        property bool reported:false
        stdinEnabled:true
        stdout:SplitParser {
            onRead:data=>{
                if(imageOwner.reported)return;
                imageOwner.reported=true;
                try {service.copyResult(JSON.parse(data).event==="copied");}
                catch(_){service.copyResult(false);}
            }
        }
        onExited:{
            if(!reported)service.copyResult(false);
            if(service.queued)Qt.callLater(service.claimImage);
        }
    }
    Component.onDestruction: if (recording) stop()
}

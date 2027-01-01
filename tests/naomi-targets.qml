pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../ui/services"
import "../ui/modules/naomi"
import "../ui/layout/PanelLayout.js" as Layout
import "../art/naomi/studio/space/space.js" as Space

TestCase {
    id: test
    name: "NaomiTargets"

    QtObject {
        id: core
        property bool ready: true
        property bool needsUpdate: false
        property bool hidden: false
        property string selected: ""
        property var windows: []
        readonly property var desktop: ({
            workspaces: [{id: "a", output: "DP-2", active: true, active_window: selected || null},
                {id: "b", output: "DP-2", active: false, active_window: "2"},
                {id: "c", output: "eDP-1", focused: true, active: true, active_window: "3"}],
            windows: windows.concat([{id: "2", workspace: "b"}, {id: "3", workspace: "c"}])
        })
        function conceals(field, output) { return hidden && field === "naomi" && output === "DP-2"; }
    }
    QtObject {
        id: perch
        property var link: core
        property bool enabled: true
        property bool fullscreen: false
        property bool overview: false
        property var display: ({name: "DP-2", x: -1440, y: -160, width: 1440, height: 900, devicePixelRatio: 1.25})
        property rect windowRect: Qt.rect(90, 190, 1000, 630)
    }
    QtObject {
        id: panel
        property bool top: false
        property bool visible: true
        property bool modalOpen: false
        property bool capsules: true
        property bool coveredByIsland: false
        property string displayName: "DP-2"
        property var island: null
        property int barHeight: capsules ? 58 : 38
        readonly property var plan: Layout.plan([[], ["tasks"], []], 1440, {tasks: 448}, 8, capsules ? 8 : 0, 30, 0)
        readonly property var placement: Layout.place(plan, 0)
        function covered(pill) { return coveredByIsland; }
    }
    NaomiTargets {
        id: targets
        source: perch
        panels: [panel]
        paused: false
    }
    function route() { return Space.NaomiSpace.dockRoute(targets.snapshot); }

    NaomiTrip {
        id: trip
        space: targets.snapshot
        size: 300
        home: onLeft ? 98 : 1342
        onLeft: false
        engaged: false
        headphones: false
        enabled3D: true
    }

    function test_headset() {
        for (const worn of [true,false]) {
            for (const kind of [0, 2]) {
                core.windows = [{id:"42", workspace:"a"}];
                core.selected = "42";
                trip.headphones = !worn;
                trip.sequence = kind;
                trip.begin();
                compare(trip.sample.clip, kind === 0 ? "Edge.Back" : "Edge.Lean");
                trip.advance(3.5);
                trip.headphones = worn;
                verify(trip.returning);
                trip.advance(2);
                verify(!trip.active);
                compare(trip.center, trip.home);
                core.windows = [];
                core.selected = "";
            }
            for (const seconds of [2, 7.8, 8.6, 13]) {
                trip.headphones = !worn;
                trip.sequence = 1;
                trip.begin();
                trip.advance(seconds + (seconds > 6 ? trip.strides * 1.2 : 0));
                trip.advance(.05);
                const start = trip.center;
                trip.headphones = worn;
                verify(trip.returning);
                compare(trip.center, start);
                let fitting = false;
                for (let i = 0; trip.active && i < 1000; ++i) {
                    if (trip.fitting) {
                        compare(trip.sample, null);
                        fitting = true;
                    }
                    const previous = trip.center;
                    trip.advance(1/30);
                    verify(Math.abs(trip.center - previous) < 11);
                }
                compare(fitting, seconds > 7);
                verify(!trip.active);
                compare(trip.center, trip.home);
                compare(trip.lift, 0);
            }
        }
        trip.sequence = 0;
    }

    function test_interrupt() {
        for (const grab of [false,true]) {
            trip.sequence = 1;
            trip.begin();
            trip.advance(12 + trip.strides * 1.2);
            trip.advance(.3);
            verify(trip.sit === 1);
            const x = trip.center;
            trip.interrupt(grab);
            compare(trip.sample, null);
            if (!grab) {
                compare(trip.center, x);
                tryVerify(() => !trip.active);
            }
            verify(!trip.active);
        }
        trip.sequence = 0;
    }

    function test_routes() {
        trip.begin();
        compare(trip.sample.clip, "Edge.Back");
        trip.advance(4);
        fuzzyCompare(trip.center, 1440 - .275 * trip.px, .01);
        trip.advance(4);
        verify(!trip.active);
        for (const side of [true, false]) {
            trip.onLeft = side;
            trip.sequence = 1;
            trip.begin();
            compare(trip.sample.clip, "Dock.Rest");
            compare(trip.direction, side ? 1 : -1);
            trip.advance(12 + trip.strides * 1.2);
            trip.advance(.1);
            compare(trip.sample.clip, "Dock.Breathe");
            fuzzyCompare(trip.center, 720, .01);
            fuzzyCompare(900 - trip.lift - .04*trip.px, 850, .01);
            panel.visible = false;
            verify(trip.returning);
            trip.advance(6);
            compare(trip.sample.clip, "Turn.90");
            trip.advance(2);
            trip.advance(12 + trip.strides * 1.2);
            trip.advance(2);
            compare(trip.center, trip.home);
            compare(trip.lift, 0);
            panel.visible = true;
        }
        core.windows = [{id:"42", workspace:"a"}];
        core.selected = "42";
        trip.begin();
        compare(trip.sample.clip, "Edge.Lean");
        trip.advance(3);
        fuzzyCompare(900 - trip.lift - trip.cut, 190, .01);
        core.windows = [];
        verify(trip.returning);
        trip.advance(4);
        verify(!trip.active);
        core.selected = "";
        trip.enabled3D = false;
        trip.begin();
        verify(!trip.active);
    }

    function test_snapshot() {
        verify(targets.snapshot.emptyDesktop);
        compare(targets.snapshot.dock, {x: -952, y: 690, width: 464, height: 42});
        verify(route().visible);
        compare(route().floorY, 690);
        panel.capsules = false;
        compare(targets.snapshot.dock.y, 702);
        panel.coveredByIsland = true;
        compare(targets.snapshot.dock, null);
        panel.coveredByIsland = false;
        panel.visible = false;
        verify(!route().visible);
        panel.visible = true;
        panel.displayName = "eDP-1";
        verify(!route().visible);
        panel.displayName = "DP-2";
        panel.island = {visible: true, backdrop: {offsetX: 440, offsetY: 625}, width: 420, height: 120};
        compare(targets.snapshot.island.x, -1000);
        verify(!route().visible);
        panel.island = null;
        core.windows = [{workspace:"a", id:"42", title:"private"}];
        verify(!targets.snapshot.emptyDesktop);
        core.selected = "42";
        compare(targets.snapshot.window, {x: -1350, y: 30, width: 1000, height: 630});
        compare(targets.snapshot.windowId, "42");
        verify(!JSON.stringify(targets.snapshot).includes("private"));
        verify(!route().visible);
        core.windows = [];
        compare(targets.snapshot.window, null);
        verify(!targets.snapshot.emptyDesktop);
        core.selected = "";
        verify(targets.snapshot.emptyDesktop);
        perch.fullscreen = true;
        verify(!route().visible);
        perch.fullscreen = false;
        panel.modalOpen = true;
        verify(targets.snapshot.blocked);
        panel.modalOpen = false;
        core.hidden = true;
        verify(targets.snapshot.blocked);
        core.hidden = false;
        verify(route().visible);
        perch.display = null;
        verify(targets.snapshot.blocked && !targets.snapshot.emptyDesktop);
    }
}

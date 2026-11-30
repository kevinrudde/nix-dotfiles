pragma Singleton

// AirPods state and actions from the tuxpods daemon (github.com/kevinrudde/tuxpods).
// `tuxpods watch` streams one JSON state per change, so this idles until the
// AirPods connect, disconnect or report something; nothing here polls. A
// missing daemon only costs a retry every few seconds.
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    property bool connected: false
    property string name: ""
    property var battery: ({})
    property var charging: ({})
    property var ears: ({})
    property string noise: ""
    property var settings: ({})

    readonly property var noiseModes: [
        { key: "off", label: "Off" },
        { key: "anc", label: "ANC" },
        { key: "transparency", label: "Transp." },
        { key: "adaptive", label: "Adaptive" }
    ]

    readonly property var toggles: [
        { key: "conversation-awareness", label: "Conversation awareness" },
        { key: "adaptive-volume", label: "Adaptive volume" },
        { key: "one-bud-anc", label: "One-bud noise cancellation" },
        { key: "volume-swipe", label: "Volume swipe" }
    ]

    // The pod that runs out first decides what the bar shows; -1 while no
    // level has been reported yet.
    readonly property int level: {
        const levels = ["left", "right", "headset"]
            .map(part => root.battery[part])
            .filter(value => value !== undefined);

        return levels.length > 0 ? Math.min(...levels) : -1;
    }

    function parts(): var {
        return ["left", "right", "case", "headset"].filter(part => root.battery[part] !== undefined);
    }

    function partLabel(part: string): string {
        return part.charAt(0).toUpperCase() + part.slice(1);
    }

    function apply(line: string): void {
        try {
            const state = JSON.parse(line);

            root.connected = !!state.connected;
            root.name = String(state.name || "");
            root.battery = state.battery || {};
            root.charging = state.charging || {};
            root.ears = state.ears || {};
            root.noise = String(state.noise || "");
            root.settings = state.settings || {};
        } catch (error) {
            root.reset();
        }
    }

    function reset(): void {
        root.connected = false;
        root.name = "";
        root.battery = {};
        root.charging = {};
        root.ears = {};
        root.noise = "";
        root.settings = {};
    }

    function setNoise(mode: string): void {
        Quickshell.execDetached(["tuxpods", "noise", mode]);
    }

    function setEnabled(setting: string, enabled: bool): void {
        Quickshell.execDetached(["tuxpods", "set", setting, enabled ? "on" : "off"]);
    }

    Process {
        id: watcher

        command: ["tuxpods", "watch"]
        running: HostFeatures.airpodsWidget

        stdout: SplitParser {
            onRead: line => root.apply(line)
        }

        onExited: {
            root.reset();
            retry.restart();
        }
    }

    Timer {
        id: retry

        interval: 5000
        onTriggered: watcher.running = HostFeatures.airpodsWidget
    }
}

import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    required property var bar
    property bool on: false
    readonly property string script: Quickshell.env("HOME") + "/dotfiles/scripts/bluelight-toggle.sh"

    implicitWidth: btn.implicitWidth
    implicitHeight: Theme.barHeight - 8

    function toggle(): void {
        Quickshell.execDetached([root.script]);
        recheck.restart();
    }

    // Polled so the icon stays right when wlsunset is started or killed elsewhere.
    Process {
        id: probe
        command: ["pgrep", "-x", "wlsunset"]
        onExited: code => root.on = code === 0
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: probe.running = true
    }

    Timer {
        id: recheck
        interval: 300
        onTriggered: probe.running = true
    }

    BarButton {
        id: btn
        anchors.fill: parent
        icon: root.on ? "󰖔" : "󰖙"
        active: root.on
        onClicked: root.toggle()
    }

    Tooltip {
        bar: root.bar
        owner: root
        show: btn.containsMouse
        text: root.on ? "Blue light filter on" : "Blue light filter off"
    }
}

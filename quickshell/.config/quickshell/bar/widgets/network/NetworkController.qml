import QtQuick
import Quickshell.Io

Item {
    id: root
    visible: false
    property bool active: false
    readonly property bool busy: actionProc.running || profileProc.running
    property alias networks: networkModel
    signal clearPassword()
    signal focusPassword()

    onActiveChanged: {
        if (active) refresh()
        else {
            selectedSsid = ""
            selectedSecurity = ""
            clearPassword()
        }
    }

    function cancelSelection() {
        selectedSsid = ""
        selectedSecurity = ""
        clearPassword()
    }

    function toggleWifi() {
        if (!busy)
            runAction(["nmcli", "radio", "wifi", wifiEnabled ? "off" : "on"], "toggle")
    }

    function disconnectWifi() {
        if (!busy)
            runAction(["sh", "-c", "nmcli -t -f DEVICE,TYPE,STATE dev | awk -F: '$2==\"wifi\" && $3==\"connected\" {print $1}' | while read -r dev; do nmcli device disconnect \"$dev\"; done"], "disconnect")
    }

    function forgetNetwork(ssid) {
        if (busy || !ssid) return
        statusMessage = "Forgetting " + ssid + "..."
        runAction(["nmcli", "connection", "delete", "id", ssid], "forget")
    }

    property bool wifiEnabled: false
    property string selectedSsid: ""
    property string statusMessage: ""

    property string selectedSecurity: ""
    property string connectionStage: ""
    property string connectionError: ""

    function signalIcon(signal) {
        if (signal < 25) return "󰤟"
        if (signal < 50) return "󰤢"
        if (signal < 75) return "󰤥"
        return "󰤨"
    }

    function refresh() {
        if (!radioProc.running)
            radioProc.running = true
    }

    function isEnterprise(security) {
        return /802\.1X|WPA[23]-Enterprise|enterprise|EAP/i
            .test(security)
    }

    function isOpen(security) {
        return security === "" || security === "--"
    }

    function runAction(args, stage) {
        if (actionProc.running)
            return

        connectionStage = stage
        actionProc.command = args
        actionProc.running = true
    }

    function selectNetwork(ssid, security) {
        if (actionProc.running || profileProc.running)
            return

        selectedSsid = ssid
        selectedSecurity = security
        connectionError = ""
        root.clearPassword()

        statusMessage = "Checking saved connection..."

        profileProc.running = true
    }

    function requestCredentials() {
        if (isEnterprise(selectedSecurity)) {
            statusMessage = "Enterprise authentication required"
            return
        }

        if (isOpen(selectedSecurity)) {
            connectNetwork(selectedSsid, "")
            return
        }

        statusMessage = "Enter password for " + selectedSsid

        Qt.callLater(function() {
            root.focusPassword()
        })
    }

    function connectNetwork(ssid, password) {
        if (actionProc.running)
            return

        if (isEnterprise(selectedSecurity)) {
            statusMessage = "802.1X authentication required"
            return
        }

        if (!isOpen(selectedSecurity) && password.length === 0) {
            statusMessage = "Password is required"
            return
        }

        statusMessage = "Connecting to " + ssid + "..."

        let args = [
            "nmcli", "--wait", "20",
            "device", "wifi", "connect", ssid
        ]

        if (!isOpen(selectedSecurity))
            args.push("password", password)

        runAction(args, "connect")
    }

    ListModel {
        id: networkModel
    }

    // Check whether Wi-Fi is enabled
    Process {
        id: radioProc

        command: [
            "env", "LC_ALL=C",
            "nmcli", "radio", "wifi"
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiEnabled = text.trim() === "enabled"

                if (root.wifiEnabled) {
                    if (!scanProc.running)
                        scanProc.running = true
                } else {
                    networkModel.clear()
                }
            }
        }
    }

    // Retrieve available networks
    Process {
        id: scanProc

        command: [
            "env", "LC_ALL=C",
            "nmcli", "-t",
            "-f", "IN-USE,SIGNAL,SECURITY,SSID",
            "device", "wifi", "list",
            "--rescan", "auto"
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                networkModel.clear()

                let seen = Object.create(null)
                let networks = []

                for (let line of text.trim().split("\n")) {
                    let fields = line.match(
                        /^(.*?):(\d+):(.*?):(.*)$/
                    )

                    if (!fields)
                        continue

                    let ssid = fields[4]
                        .replace(/\\:/g, ":")
                        .replace(/\\\\/g, "\\")

                    if (!ssid || seen[ssid])
                        continue

                    seen[ssid] = true

                    networks.push({
                        ssid: ssid,
                        signal: parseInt(fields[2]),
                        security: fields[3],
                        connected: fields[1] === "*"
                    })
                }

                networks.sort(function(a, b) {
                    if (a.connected !== b.connected)
                        return a.connected ? -1 : 1

                    return b.signal - a.signal
                })

                for (let network of networks)
                    networkModel.append(network)
            }
        }
    }

    Process {
        id: actionProc

        stdout: StdioCollector {
            id: actionOutput
        }

        stderr: StdioCollector {
            id: actionError
        }

        onExited: function(exitCode, exitStatus) {
            const stage = root.connectionStage

            root.connectionStage = ""
            actionProc.command = []

            if (exitCode === 0) {
                root.statusMessage =
                    stage === "forget" ? "Network forgotten" :
                    (stage === "saved" || stage === "connect"
                        ? "Connected successfully" : "")

                root.connectionError = ""
                root.selectedSsid = ""
                root.selectedSecurity = ""

                root.clearPassword()

                root.refresh()
                return
            }

            root.connectionError =
                actionError.text.trim() || "Connection failed"

            if (stage === "saved" && root.active && root.selectedSsid !== "") {
                // Saved credentials failed.
                // Fall back to password authentication.
                root.requestCredentials()
            } else {
                root.statusMessage = root.connectionError
            }

            root.refresh()
        }
    }

    Process {
        id: profileProc

        command: [
            "nmcli", "--escape", "no", "-g", "NAME",
            "connection", "show"
        ]

        stdout: StdioCollector {
            id: profileOutput
        }

        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0) {
                root.statusMessage = "Cannot read saved networks"
                return
            }

            if (!root.active || !root.selectedSsid)
                return

            const profiles = profileOutput.text.trim().split("\n")

            const saved = profiles.includes(root.selectedSsid)

            if (saved) {
                root.statusMessage =
                    "Connecting using saved profile..."

                root.runAction([
                    "nmcli", "--wait", "20",
                    "connection", "up",
                    "id", root.selectedSsid
                ], "saved")

            } else {
                root.requestCredentials()
            }
        }
    }

    Timer {
        interval: 5000
        running: root.active
        repeat: true

        onTriggered: {
            if (!root.busy)
                root.refresh()
        }
    }
}

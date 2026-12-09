import QtQuick
import Quickshell.Io

Item {
    id: root
    visible: false
    property bool active: false
    readonly property bool busy: actionProc.running || profileProc.running
        || disconnectScanProc.running || disconnectProc.running
    property var disconnectQueue: []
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
        if (busy)
            return

        connectionError = ""
        statusMessage = "Disconnecting Wi-Fi..."
        disconnectScanProc.running = true
    }

    function disconnectNext() {
        if (disconnectQueue.length === 0) {
            statusMessage = "Wi-Fi disconnected"
            connectionError = ""
            refresh()
            return
        }

        const queue = disconnectQueue.slice()
        const device = queue.shift()
        disconnectQueue = queue
        disconnectProc.command = ["nmcli", "device", "disconnect", device]
        disconnectProc.running = true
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
    property string pendingPassword: ""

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

        if (!isOpen(selectedSecurity)) {
            args.splice(1, 0, "--ask")
            pendingPassword = password
        }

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
        id: disconnectScanProc

        command: [
            "env", "LC_ALL=C", "nmcli", "--escape", "no",
            "-t", "-f", "DEVICE,TYPE,STATE", "device", "status"
        ]

        stdout: StdioCollector {
            id: disconnectDeviceOutput
        }

        stderr: StdioCollector {
            id: disconnectDeviceError
        }

        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0) {
                root.connectionError =
                    disconnectDeviceError.text.trim()
                    || "Could not list network devices"
                root.statusMessage = root.connectionError
                return
            }

            const devices = []
            for (const line of disconnectDeviceOutput.text.trim().split("\n")) {
                const fields = line.split(":")
                if (fields[0] && fields[1] === "wifi"
                    && fields.slice(2).join(":").startsWith("connected"))
                    devices.push(fields[0])
            }

            root.disconnectQueue = devices
            root.connectionError = ""
            if (devices.length === 0) {
                root.statusMessage = "No connected Wi-Fi devices"
                return
            }

            root.disconnectNext()
        }
    }

    Process {
        id: disconnectProc

        stderr: StdioCollector {
            id: disconnectError
        }

        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0) {
                root.connectionError =
                    disconnectError.text.trim() || "Disconnect failed"
                root.statusMessage = root.connectionError
                root.disconnectQueue = []
                return
            }

            root.disconnectNext()
        }
    }

    Process {
        id: actionProc

        stdinEnabled: true

        stdout: StdioCollector {
            id: actionOutput
        }

        stderr: StdioCollector {
            id: actionError
        }

        onStarted: {
            if (root.pendingPassword !== "") {
                actionProc.write(root.pendingPassword + "\n")
                root.pendingPassword = ""
            }
        }

        onExited: function(exitCode, exitStatus) {
            root.pendingPassword = ""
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

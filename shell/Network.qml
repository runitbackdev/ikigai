pragma Singleton
import Quickshell
import Quickshell.Networking as Net
import QtQuick

// NetworkManager through Quickshell.Networking: the wired and Wi-Fi state, the networks in
// range, and connect, disconnect, forget and the radio switch. Everything here is a binding
// on the service's objects, so a change in NetworkManager is a change here with nothing to
// poll. The module is imported under a name because it has a `Network` type of its own.
//
// A new secured network is connected with its password and NetworkManager keeps the key in
// the profile it makes. A failure forgets that profile again, so the network asks next time
// rather than staying broken.
Singleton {
    id: root

    readonly property bool wifiHardware: Net.Networking.wifiHardwareEnabled
    readonly property bool wifiEnabled: Net.Networking.wifiEnabled
    readonly property var devices: Net.Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === Net.DeviceType.Wifi) ?? null
    readonly property bool wired: devices.some(d => d.type === Net.DeviceType.Wired && d.connected)
    readonly property string wifiDevice: wifi ? wifi.name : ""
    // Networks in range: { ssid, strength, secure, active, saved }, active first, then by strength.
    readonly property var networks: {
        const found = [];
        for (const n of wifi ? wifi.networks.values : []) {
            if (n.name === "")
                continue;
            found.push({
                ssid: n.name,
                strength: Math.round(n.signalStrength * 100),
                secure: n.security !== Net.WifiSecurityType.Open,
                active: n.connected,
                saved: n.known
            });
        }
        found.sort((a, b) => (b.active - a.active) || (b.strength - a.strength));
        return found;
    }
    readonly property var current: networks.find(n => n.active) ?? null
    readonly property string ssid: current ? current.ssid : ""
    readonly property int strength: current ? current.strength : 0

    property string pending: ""
    // The network object of the pending connect, and whether this connect made its profile.
    property var target: null
    property bool fresh: false
    property string error: ""
    // The secured network the password window is open for.
    property string asking: ""

    // The welcome card asks for the rail's network card; Bar answers.
    signal cardRequested

    readonly property bool online: Net.Networking.connectivity === Net.NetworkConnectivity.Full
    readonly property bool connected: ssid !== "" || wired
    // The cable's connector when it is up, like every other desktop, then the Wi-Fi arcs.
    readonly property string icon: wired ? "brand:ethernet" : ssid !== "" ? wifiIcon(strength) : !wifiHardware ? "network-slash" : wifiEnabled ? "wifi-x" : "wifi-slash"

    function wifiIcon(level) {
        return level >= 66 ? "wifi-high" : level >= 33 ? "wifi-medium" : level > 0 ? "wifi-low" : "wifi-none";
    }

    function find(name) {
        return (wifi ? wifi.networks.values : []).find(n => n.name === name) ?? null;
    }

    // The device scans only while asked to. The card asks when it opens and every 15 s
    // while it is up; twenty seconds after the last ask the scanner goes quiet again.
    function scan() {
        if (!wifi)
            return;
        wifi.scannerEnabled = true;
        quiet.restart();
    }

    function connect(name, password) {
        const network = find(name);
        error = "";
        if (!network) {
            error = "Couldn't connect";
            return;
        }
        console.info("network connect", network.known ? "saved" : "new");
        pending = name;
        target = network;
        fresh = !network.known;
        patience.restart();
        if (network.known || network.security === Net.WifiSecurityType.Open)
            network.connect();
        else
            network.connectWithPsk(password);
    }

    function disconnect() {
        if (wifi)
            wifi.disconnect();
    }

    function forget(name) {
        const network = find(name);
        if (network)
            network.forget();
    }

    function setWifi(on) {
        Net.Networking.wifiEnabled = on;
    }

    function failed(reason) {
        if (pending === "")
            return;
        console.warn("network connect failed", reason);
        if (fresh && target && target.known)
            target.forget();
        settled();
        error = "Couldn't connect";
    }

    function settled() {
        patience.stop();
        pending = "";
        target = null;
        fresh = false;
    }

    onSsidChanged: {
        if (pending !== "" && ssid === pending) {
            settled();
            error = "";
        }
    }

    Connections {
        target: root.target

        function onConnectionFailed(reason) {
            root.failed(Net.ConnectionFailReason.toString(reason));
        }
    }

    // What `nmcli -w 30` was: a connect that has neither landed nor failed by now has failed.
    Timer {
        id: patience
        interval: 30000
        onTriggered: root.failed("timeout")
    }

    Timer {
        id: quiet
        interval: 20000
        onTriggered: {
            if (root.wifi)
                root.wifi.scannerEnabled = false;
        }
    }
}

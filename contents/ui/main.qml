/*
 * X-Seti - Jan 2019, Dec 2026 - SmartLife Controller: the widget
 * this belongs in contents/ui/main.qml - Version: 6
 */
import QtQuick
import QtQuick.Layouts
import QtCore as Core
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami
import "../code/names.js" as Names

// Functions - run, refresh, refreshNow, ask, press, sendWaiting, take, isOn, isAway, awayNames, buttonAway, shownName, look, openSettings, setLook

PlasmoidItem {
    id: root

    property var devices: []
    property var buttons: []             // Tap-to-Runs: [{id, name}]
    property var taps: []                // buttons pressed and not sent yet
    property string tapping: ""          // the one running now
    property string problem: ""
    signal tapped(string id, bool good)

    readonly property var palette: ["#22b0a9", "#e78268", "#64a992", "#7d88ca", "#df8b51", "#de7896", "#71a657", "#8f95a0"]
    readonly property var icons: ["tap", "sun", "moon", "home", "off", "light", "plug", "switch"]
    readonly property var looks: { try { return JSON.parse(Plasmoid.configuration.looks) } catch (e) { return {} } }
    property bool isSetup: true
    property bool working: true          // false when the smartlife command is missing
    property string opened: ""           // the device whose own page is showing
    property var waiting: ({})           // changes not sent yet: {device id: {code: value}}
    property bool sending: false
    property double lastFind: 0
    readonly property int onCount: devices.filter(d => isOn(d)).length

    // Plasma never frees the memory of a command it hasn't seen before, so what to switch goes through
    // a small file, not the command line. It also gives back the last answer, without running anything,
    // when the same command is used twice in a row: hence a number on the end, going round 1 to 8.
    property int turn: 0
    readonly property string prog: "$HOME/.local/bin/smartlife"

    Plasmoid.icon: "org.mooheda.smartlife"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: i18n("SmartLife")
    toolTipSubText: !working || !isSetup ? i18n("Not set up yet")
                  : onCount ? devices.filter(d => isOn(d)).map(d => d.name).join(", ") + " " + i18n("on")
                  : i18n("Everything is off")

    Core.Settings {
        id: requestFile
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.GenericConfigLocation) + "/plasma-smartlife/request.ini"
    }

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            const what = source.split(" ")[1]
            if (data["exit code"] === 127) { root.working = false; return }
            root.working = true
            if (what === "do") root.sending = false
            if (what === "tap") {
                let r = { error: i18n("No answer: is the internet on?") }
                try { r = JSON.parse(data.stdout) } catch (e) { console.warn("SmartLife:", data.stderr) }
                root.problem = r.error
                root.tapped(root.tapping, !r.error)
                root.tapping = ""; root.sending = false
                later.restart()                          // what it did shows in Devices a moment later
            } else if (what !== "find") {
                try {
                    const r = JSON.parse(data.stdout)
                    root.take(r)
                    if (what === "do") root.problem = r.error ?? ""
                    if (what === "refresh") root.refreshing = false
                } catch (e) { console.warn("SmartLife:", data.stderr) }
                if (what === "do") later.restart()
            } else root.refresh()
            root.sendWaiting()
        }
    }

    function run(what) { turn = turn % 8 + 1; exec.connectSource(prog + " " + what + " " + turn) }
    // "look" asks Tuya afresh, for devices that can't be reached directly: only while someone is watching
    property bool refreshing: false      // the refresh button was pressed
    function refreshNow() { if (!refreshing) { refreshing = true; problem = ""; run("refresh"); giveUp.restart() } }
    Timer { id: giveUp; interval: 45000; onTriggered: root.refreshing = false }
    function refresh() { if (!sending) run(expanded ? "look" : "status") }
    // Off at the wall (or no WiFi): Tuya or the device itself was asked, and it isn't there.
    // A button is, when everything it switches is.
    function isAway(d) { return d.known && !d.online }
    function awayNames(b) { return (b.devices ?? []).map(id => devices.find(d => d.id === id)).filter(d => d && isAway(d)).map(d => d.name.trim()) }
    function buttonAway(b) { const n = b.devices?.length ?? 0; return n > 0 && awayNames(b).length === n }
    readonly property string offWall: Plasmoid.configuration.offWall
    // What the two lists show, as text: devices answer every few seconds, and a list that's made again each time
    // would jump under the pointer. Text only counts as changed when it is.
    readonly property string buttonIds: buttons.filter(b => !looks[b.id]?.hidden && !(offWall === "hide" && buttonAway(b))).map(b => b.id).join()
    readonly property string deviceIds: devices.filter(d => d.online).concat(devices.filter(d => !d.online))
                                               .filter(d => !looks[d.id]?.hidden && !(offWall === "hide" && isAway(d))).map(d => d.id).join()
    function isOn(d) { return d.online && ["light", "switch", "plug"].includes(d.kind) && d.values[d.main] === true }

    // Change one thing. Shows at once; the device's own answer follows.
    function ask(id, code, value) {
        const w = waiting
        w[id] = Object.assign({}, w[id], { [code]: value })
        waiting = w
        devices = devices.map(d => d.id !== id ? d
            : Object.assign({}, d, { values: Object.assign({}, d.values, { [code]: value }) }))
        gather.restart()
    }
    function press(id) {
        if (tapping === id || taps.includes(id)) return
        taps = taps.concat(id); problem = ""
        sendWaiting()
    }
    function sendWaiting() {
        if (sending) return
        let what = "do", request = waiting
        if (taps.length) {
            what = "tap"; tapping = taps[0]; taps = taps.slice(1)
            request = { press: { [tapping]: 1 } }
        } else if (!Object.keys(waiting).length) return
        else waiting = ({})
        requestFile.setValue("request", Qt.btoa(JSON.stringify(request)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""))
        requestFile.sync()
        sending = true
        run(what)
    }
    function take(r) {
        isSetup = r.setup
        if (r.buttons && JSON.stringify(r.buttons) !== JSON.stringify(buttons)) buttons = r.buttons
        if (sending && !r.part) return                       // an old answer: a change is on its way
        // keep what has been asked for but not sent
        const fresh = r.devices.map(d => waiting[d.id] ? Object.assign({}, d, { values: Object.assign({}, d.values, waiting[d.id]) }) : d)
        devices = r.part ? devices.map(d => fresh.find(f => f.id === d.id) ?? d) : fresh
        // working, but not reached directly: it may have a new address. Looking knocks on every device's door,
        // so not often: once at the start, then every 6 hours
        if (!r.part && devices.some(d => d.via === "tuya" && !d.hub) && Date.now() - lastFind > 21600000) {
            lastFind = Date.now(); run("find")
        }
    }

    function shownName(b) { return looks[b.id]?.name || Names.tidy(b.name) }
    // A button's colour and icon: chosen by you, or worked out from its name.
    // One colour for each room, in the order they appear; "both" and "all" ones have their own.
    function look(b) {
        const room = n => n.replace(/["“”]/g, "").toLowerCase().replace(/\b(left|right)\b.*/, "side").replace(/\b(switch|on|off|bright\w*|dark\w*|dim\w*|night|lights?|lamp|toggle|\d+)\b.*$/, "").replace(/\s+/g, "") || n
        const name = shownName(b).toLowerCase()
        const rooms = []
        for (const x of buttons) { const s = shownName(x); if (!/\b(all|both)\b/i.test(s) && !rooms.includes(room(s))) rooms.push(room(s)) }
        const auto = {
            color: /\ball\b/.test(name) ? palette[/\boff\b/.test(name) ? 0 : 1] : /\bboth\b/.test(name) ? palette[7] : palette[2 + rooms.indexOf(room(shownName(b))) % 5],
            icon: /\ball\b/.test(name) ? (/\boff\b/.test(name) ? "off" : "home") : /bright/.test(name) ? "sun" : /\b(dark|dim|night)/.test(name) ? "moon" : /\boff$/.test(name) ? "off" : /\bon$/.test(name) ? "light" : "tap"
        }
        return Object.assign(auto, looks[b.id])
    }
    readonly property int hiddenCount: buttons.concat(devices).filter(b => looks[b.id]?.hidden).length
    function openSettings() { Plasmoid.internalAction("configure")?.trigger() }
    function setLook(id, change) {
        const l = Object.assign({}, looks)
        if (change) l[id] = Object.assign({}, l[id], change); else delete l[id]
        Plasmoid.configuration.looks = JSON.stringify(l)
    }

    Timer { id: later; interval: 1500; onTriggered: root.refresh() }
    Timer { id: gather; interval: 150; onTriggered: root.sendWaiting() }
    Timer {
        interval: root.expanded ? 5000 : 60000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Add or remove devices and buttons..."); icon.name: "list-add"
            onTriggered: root.openSettings()
        }
    ]

    compactRepresentation: MouseArea {
        property bool wasExpanded
        hoverEnabled: true
        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded
        Kirigami.Icon {
            anchors.fill: parent
            source: Qt.resolvedUrl("../icons/org.mooheda.smartlife.svg")
            active: parent.containsMouse
            opacity: root.onCount ? 1 : 0.55              // bright while something is on
        }
    }

    fullRepresentation: PlasmaComponents.Page {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: Kirigami.Units.gridUnit * 34
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.minimumHeight: Kirigami.Units.gridUnit * 12

        header: PlasmaComponents.TabBar {
            visible: root.working && root.isSetup
            height: visible ? implicitHeight : 0
            currentIndex: Plasmoid.configuration.page
            onCurrentIndexChanged: Plasmoid.configuration.page = currentIndex
            PlasmaComponents.TabButton { text: i18n("Buttons") }
            PlasmaComponents.TabButton { text: i18n("Devices") }
        }
        footer: ColumnLayout {
            spacing: 0
            visible: root.working && root.isSetup
            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    leftPadding: Kirigami.Units.smallSpacing
                    font: Kirigami.Theme.smallFont; opacity: 0.6
                    text: root.hiddenCount ? i18np("1 left out", "%1 left out", root.hiddenCount) : ""
                }
                PlasmaComponents.BusyIndicator { visible: root.refreshing; running: visible; implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth }
                PlasmaComponents.ToolButton {
                    icon.name: "view-refresh"; text: i18n("Refresh: see what's on and what's off at the wall")
                    display: PlasmaComponents.ToolButton.IconOnly
                    enabled: !root.refreshing
                    onClicked: root.refreshNow()
                    PlasmaComponents.ToolTip { text: parent.text }
                }
                PlasmaComponents.ToolButton {
                    icon.name: "configure"; text: i18n("Settings, add or remove")
                    display: PlasmaComponents.ToolButton.IconOnly
                    onClicked: root.openSettings()
                    PlasmaComponents.ToolTip { text: parent.text }
                }
            }
          PlasmaComponents.Label {
            Layout.fillWidth: true
            visible: !!root.problem
            padding: Kirigami.Units.smallSpacing
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.negativeTextColor
            text: root.problem
          }
        }

        PlasmaComponents.ScrollBar { id: gridBar; visible: grid.visible; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
        GridView {
            id: grid
            visible: root.working && root.isSetup && Plasmoid.configuration.page === 0
            // room is always kept for the scroll bar: if the width changed with it, the buttons would move,
            // the bar would go, the buttons would move back... for ever, and the panel freezes
            anchors { fill: parent; topMargin: Kirigami.Units.largeSpacing; rightMargin: gridBar.implicitWidth }
            PlasmaComponents.ScrollBar.vertical: gridBar
            readonly property int tileSize: Plasmoid.configuration.tileSize
            readonly property int columns: Math.max(1, Math.floor(width / Math.max(tileSize + Kirigami.Units.largeSpacing * 2, letters.height * 3)))
            FontMetrics { id: letters; font.pointSize: Plasmoid.configuration.fontSize }
            clip: true
            cellWidth: Math.floor(width / columns)
            cellHeight: tileSize + Math.ceil(letters.lineSpacing) * Plasmoid.configuration.nameLines + Kirigami.Units.smallSpacing + Kirigami.Units.largeSpacing
            model: root.buttonIds ? root.buttonIds.split(",") : []
            delegate: ButtonTile {
                id: tile
                required property string modelData
                readonly property var button: root.buttons.find(b => b.id === modelData) ?? ({ id: modelData, name: "" })
                readonly property var mine: root.look(button)
                away: root.offWall === "dim" && root.buttonAway(button)
                note: { const n = root.awayNames(button); return n.length ? i18n("Off at the wall: %1", n.join(", ")) : "" }
                width: grid.cellWidth; height: grid.cellHeight
                name: root.shownName(button); tint: mine.color; icon: mine.icon
                size: grid.tileSize; look: Plasmoid.configuration.tileStyle
                fontSize: Plasmoid.configuration.fontSize; lines: Plasmoid.configuration.nameLines
                busy: root.tapping === modelData || root.taps.includes(modelData)
                onPressed_: root.press(modelData)
                onEdit: { editor.button = button; editor.open() }
                Connections { target: root; function onTapped(id, good) { if (id === tile.modelData) tile.flash(good) } }
            }
            PlasmaComponents.Label {
                anchors.centerIn: parent; width: parent.width - Kirigami.Units.gridUnit * 2
                visible: !root.buttons.length
                wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; opacity: 0.7
                text: i18n("No Tap-to-Run buttons. Make some in the Smart Life app (Scene tab), then run: smartlife buttons")
            }
        }

        // Right click on a button: its colour and icon
        PlasmaComponents.Popup {
            id: editor
            property var button: null
            readonly property var mine: button ? root.look(button) : null
            anchors.centerIn: parent
            modal: true
            padding: Kirigami.Units.largeSpacing
            contentItem: ColumnLayout {
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Heading { level: 4; text: i18n("Button") }
                PlasmaComponents.TextField {
                    id: newName
                    Layout.fillWidth: true
                    text: editor.button ? root.shownName(editor.button) : ""
                    placeholderText: i18n("Name")
                    onEditingFinished: if (editor.button && text.trim() && text !== root.shownName(editor.button)) root.setLook(editor.button.id, { name: text.trim() })
                }
                Grid {
                    columns: 8; spacing: Kirigami.Units.smallSpacing
                    Repeater {
                        model: root.palette
                        Rectangle {
                            required property string modelData
                            width: Kirigami.Units.gridUnit * 1.6; height: width; radius: width * 0.22; color: modelData
                            border.width: editor.mine?.color === modelData ? 2 : 0; border.color: Kirigami.Theme.textColor
                            TapHandler { onTapped: root.setLook(editor.button.id, { color: parent.modelData }) }
                        }
                    }
                    Repeater {
                        model: root.icons
                        Rectangle {
                            required property string modelData
                            width: Kirigami.Units.gridUnit * 1.6; height: width; radius: width * 0.22
                            color: editor.mine?.color ?? "grey"
                            border.width: editor.mine?.icon === modelData ? 2 : 0; border.color: Kirigami.Theme.textColor
                            Kirigami.Icon { anchors.fill: parent; anchors.margins: parent.width * 0.2; source: Qt.resolvedUrl("../icons/" + parent.modelData + ".svg"); isMask: true; color: "white" }
                            TapHandler { onTapped: root.setLook(editor.button.id, { icon: parent.modelData }) }
                        }
                    }
                }
                RowLayout {
                    PlasmaComponents.Button { text: i18n("Hide"); icon.name: "view-hidden"; onClicked: { root.setLook(editor.button.id, { hidden: true }); editor.close() } }
                    PlasmaComponents.Button { text: i18n("Reset"); icon.name: "edit-undo"; onClicked: root.setLook(editor.button.id, null) }
                    Item { Layout.fillWidth: true }
                    PlasmaComponents.Button { text: i18n("Done"); onClicked: editor.close() }
                }
            }
        }

        PlasmaComponents.ScrollBar { id: listBar; visible: list.visible; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
        ListView {
            id: list
            visible: root.working && root.isSetup && Plasmoid.configuration.page === 1 && !details.visible
            anchors { fill: parent; rightMargin: listBar.implicitWidth }
            PlasmaComponents.ScrollBar.vertical: listBar
            // what answers first; the rest, greyed, below. Ids only, so rows stay put while values change
            model: root.deviceIds ? root.deviceIds.split(",") : []
            spacing: Kirigami.Units.smallSpacing
            clip: true
            delegate: DeviceItem {
                required property string modelData
                width: ListView.view.width
                device: root.devices.find(d => d.id === modelData) ?? null
                fontSize: Plasmoid.configuration.fontSize
                dimAway: root.offWall !== "normal"
                onAsked: (code, value) => root.ask(modelData, code, value)
                onDetails: root.opened = modelData
            }
        }
        // one device's own page
        PlasmaComponents.ScrollBar { id: pageBar; visible: details.visible; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
        Flickable {
            id: details
            visible: root.working && root.isSetup && Plasmoid.configuration.page === 1 && root.opened !== ""
            anchors { fill: parent; margins: Kirigami.Units.smallSpacing; rightMargin: pageBar.implicitWidth + Kirigami.Units.smallSpacing }
            PlasmaComponents.ScrollBar.vertical: pageBar
            contentWidth: width; contentHeight: everything.implicitHeight
            clip: true
            DeviceDetails {
                id: everything
                width: details.width
                device: root.devices.find(d => d.id === root.opened) ?? null
                fontSize: Plasmoid.configuration.fontSize
                onAsked: (code, value) => root.ask(root.opened, code, value)
                onBack: root.opened = ""
                onLeaveOut: { root.setLook(root.opened, { hidden: true }); root.opened = "" }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 2
            visible: !root.working || !root.isSetup
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Heading {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                level: 3; text: i18n("Connect your Smart Life devices")
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                text: i18n("Run this once in a terminal, with the Smart Life app to hand. It shows a QR code to scan.")
            }
            PlasmaComponents.TextField {
                id: line
                Layout.fillWidth: true
                readOnly: true
                font.family: "monospace"
                text: "bash " + decodeURIComponent(Qt.resolvedUrl("../code/setup.sh").toString().replace("file://", ""))
            }
            PlasmaComponents.Button {
                Layout.alignment: Qt.AlignHCenter
                icon.name: "edit-copy"; text: i18n("Copy")
                onClicked: { line.selectAll(); line.copy(); line.deselect() }
            }
        }
    }
}

/*
 * X-Seti - Dec 2026 - SmartLife Controller: settings - which devices and buttons are in the widget
 * this belongs in contents/ui/ConfigItems.qml - Version: 1
 */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as Plasma5Support
import "../code/names.js" as Names

// Functions - run, shown, show, showAll

KCM.SimpleKCM {
    id: page
    property string cfg_looks
    readonly property var looks: { try { return JSON.parse(cfg_looks) } catch (e) { return {} } }
    property var buttons: []
    property var devices: []
    property bool isSetup: true
    property bool looking: false
    property string news: ""

    function shown(id) { return !looks[id]?.hidden }
    function show(id, on) {
        const l = Object.assign({}, looks), one = Object.assign({}, l[id])
        if (on) delete one.hidden; else one.hidden = true
        if (Object.keys(one).length) l[id] = one; else delete l[id]
        cfg_looks = JSON.stringify(l)
    }
    function showAll(list, on) { for (const x of list) show(x.id, on) }

    // the number on the end: Plasma gives back the last answer when a command is used twice in a row
    property int turn: 0
    function run(what) { turn = turn % 8 + 1; exec.connectSource("$HOME/.local/bin/smartlife " + what + " " + turn) }
    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            let r = null
            try { r = JSON.parse(data.stdout) } catch (e) {}
            if (source.split(" ")[1] === "sync") {
                page.looking = false
                page.news = !r ? i18n("No answer: is the internet on?") : r.error ? r.error
                          : !r.added.length && !r.gone.length ? i18n("Nothing new.")
                          : [r.added.length ? i18n("New: %1.", r.added.join(", ")) : "", r.gone.length ? i18n("No longer in the app: %1.", r.gone.join(", ")) : ""].join(" ")
                page.run("names")
            } else if (r) { page.isSetup = r.setup; page.buttons = r.buttons; page.devices = r.devices }
            else page.isSetup = false
        }
    }
    Component.onCompleted: run("names")

    component Items: ColumnLayout {
        id: items
        property string title
        property var list: []
        Layout.fillWidth: true
        spacing: 0
        RowLayout {
            Kirigami.Heading { level: 3; Layout.fillWidth: true; text: items.title + "  " + i18n("%1 of %2", items.list.filter(x => page.shown(x.id)).length, items.list.length) }
            QQC2.ToolButton { text: i18n("All"); onClicked: page.showAll(items.list, true) }
            QQC2.ToolButton { text: i18n("None"); onClicked: page.showAll(items.list, false) }
        }
        Repeater {
            model: items.list
            QQC2.CheckBox {
                required property var modelData
                Layout.fillWidth: true
                text: (page.looks[modelData.id]?.name || (modelData.kind ? modelData.name : Names.tidy(modelData.name))) + (modelData.found === false || modelData.hub ? "  (" + i18n("through Tuya") + ")" : "")
                checked: page.shown(modelData.id)
                onToggled: page.show(modelData.id, checked)
            }
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: page.isSetup ? i18n("Tick what you want in the widget. Taking something out here doesn't remove it from the Smart Life app, and you can put it back at any time.")
                               : i18n("Not set up yet: open the widget to see how.")
        }
        RowLayout {
            visible: page.isSetup
            QQC2.Button {
                icon.name: "view-refresh"; text: i18n("Look for new ones")
                enabled: !page.looking
                onClicked: { page.looking = true; page.news = i18n("Looking: this can take a minute..."); page.run("sync") }
            }
            QQC2.BusyIndicator { visible: page.looking; running: visible; implicitHeight: Kirigami.Units.gridUnit * 1.5; implicitWidth: implicitHeight }
            QQC2.Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: page.news || i18n("After adding a device or a Tap-to-Run in the Smart Life app.") }
        }
        Items { visible: page.isSetup; title: i18n("Devices"); list: page.devices }
        Items { visible: page.isSetup; title: i18n("Buttons"); list: page.buttons }
    }
}

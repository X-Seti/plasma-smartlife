/*
 * X-Seti - Jan 2019, Dec 2026 - SmartLife Controller: one device in the list
 * this belongs in contents/ui/DeviceItem.qml - Version: 4
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Functions - first, reading

ColumnLayout {
    id: item

    property var device: null
    property int fontSize: 9
    signal asked(string code, var value)
    signal details()
    property bool dimAway: true

    readonly property var values: device?.values ?? ({})
    readonly property var controls: device?.controls ?? ({})
    readonly property bool online: device?.online ?? false
    readonly property bool on: online && values[device.main] === true
    readonly property string bright: first(["bright_value_v2", "bright_value", "bright_value_1"])
    readonly property bool inColour: values["work_mode"] === "colour"
    function first(codes) { return codes.find(c => controls[c]?.set) ?? "" }
    function reading() {
        if (!device) return ""
        if (!online) return device.known ? i18n("Off at the wall, or no WiFi") : i18n("Not answering")
        const out = []
        for (const c of ["va_temperature", "temp_current", "va_humidity", "humidity_value", "cur_power"]) {
            if (values[c] === undefined || values[c] === null) continue
            out.push(values[c] + ({ va_temperature: "°", temp_current: "°", cur_power: " W" }[c] ?? "%"))
        }
        if (device.main) out.unshift(on ? i18n("On") : i18n("Off"))
        if (on && bright && !inColour) out.push(Math.round(values[bright] * 100 / controls[bright].max) + "%")
        if (values["countdown_1"] > 0) out.push(i18n("timer: %1 min", Math.ceil(values["countdown_1"] / 60)))
        return out.join("  ·  ")
    }

    spacing: 0
    opacity: online || !dimAway ? 1 : 0.45

    TapHandler { acceptedButtons: Qt.RightButton; onTapped: item.details() }
    RowLayout {
        Layout.fillWidth: true
        Layout.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.largeSpacing
        Kirigami.Icon {
            implicitWidth: Kirigami.Units.iconSizes.medium; implicitHeight: implicitWidth
            source: Qt.resolvedUrl("../icons/" + (({ light: "light", plug: "plug", sensor: "sensor", heating: "sensor" })[item.device?.kind] ?? "switch") + ".svg")
            isMask: true
            opacity: item.on || item.device?.kind === "sensor" ? 1 : 0.45
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            PlasmaComponents.Label { Layout.fillWidth: true; elide: Text.ElideRight; font.pointSize: item.fontSize + 1; text: item.device?.name ?? "" }
            PlasmaComponents.Label {
                Layout.fillWidth: true; elide: Text.ElideRight
                font.pointSize: item.fontSize; opacity: 0.7; text: item.reading()
            }
        }
        PlasmaComponents.ToolButton {
            icon.name: "arrow-right"
            display: PlasmaComponents.ToolButton.IconOnly
            text: i18n("Settings, colours and timer")
            onClicked: item.details()
        }
        PlasmaComponents.Switch {
            visible: !!item.device?.main
            enabled: item.online
            checked: item.on
            Accessible.name: item.device?.name ?? ""
            onClicked: { const v = checked; checked = Qt.binding(() => item.on); item.asked(item.device.main, v) }
        }
    }
}

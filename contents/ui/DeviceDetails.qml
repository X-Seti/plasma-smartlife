/*
 * X-Seti - Dec 2026 - SmartLife Controller: everything one device can do (right-click it in the list)
 * this belongs in contents/ui/DeviceDetails.qml - Version: 1
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Functions - first, set, title, choice, mix, lasts, endsAt

ColumnLayout {
    id: page

    property var device: null
    property int fontSize: 9
    signal asked(string code, var value)
    signal back()
    signal leaveOut()

    readonly property var values: device?.values ?? ({})
    readonly property var controls: device?.controls ?? ({})
    readonly property bool online: device?.online ?? false
    readonly property string main: device?.main ?? ""
    readonly property string bright: first(["bright_value_v2", "bright_value", "bright_value_1"])
    readonly property string warm: first(["temp_value_v2", "temp_value"])
    readonly property string colour: first(["colour_data_v2", "colour_data"])
    readonly property string timer: first(["countdown_1", "countdown", "countdown_led"])
    readonly property bool inColour: values["work_mode"] === "colour"
    // the rest, by kind of control. Left out: things that only mean something to the app
    readonly property var hiddenCodes: [main, bright, warm, colour, timer, "work_mode", "scene_data_v2", "scene_data", "music_data", "control_data", "cycle_time", "random_time", "switch_inching", "flash_scene_1", "flash_scene_2", "flash_scene_3", "flash_scene_4", "fault"]
    readonly property var rest: Object.keys(controls).filter(c => !hiddenCodes.includes(c) && !/_coe$/.test(c))
    readonly property var switches: rest.filter(c => controls[c].set && controls[c].type === "Boolean")
    readonly property var choices: rest.filter(c => controls[c].set && controls[c].type === "Enum" && (controls[c].range ?? []).length > 1)
    readonly property var numbers: rest.filter(c => controls[c].set && controls[c].type === "Integer" && controls[c].max > controls[c].min)
    readonly property var readings: rest.filter(c => !controls[c].set && values[c] !== undefined && values[c] !== null)

    function first(codes) { return codes.find(c => controls[c]?.set) ?? "" }
    function set(code, v) { page.asked(code, v) }
    function title(code) {
        const known = { cur_power: i18n("Power"), cur_current: i18n("Current"), cur_voltage: i18n("Voltage"), add_ele: i18n("Energy used"), child_lock: i18n("Child lock"),
                        relay_status: i18n("After a power cut"), light_mode: i18n("Indicator light"), overcharge_switch: i18n("Stop when charged"), va_temperature: i18n("Temperature"),
                        temp_current: i18n("Temperature"), va_humidity: i18n("Humidity"), humidity_value: i18n("Humidity"), temp_unit_convert: i18n("Shows degrees in"), battery_percentage: i18n("Battery") }
        const t = known[code] ?? code.replace(/_/g, " ").replace(/ v2$/, "")
        return t.charAt(0).toUpperCase() + t.slice(1)
    }
    function choice(code, v) {
        const known = { relay_status: { off: i18n("Stays off"), on: i18n("Turns on"), power_off: i18n("Stays off"), power_on: i18n("Turns on"), memory: i18n("As it was"), last: i18n("As it was") },
                        light_mode: { relay: i18n("On when the plug is on"), pos: i18n("On when the plug is off"), none: i18n("Always off"), on: i18n("Always on") }, temp_unit_convert: { c: "°C", f: "°F" } }
        return known[code]?.[v] ?? String(v).replace(/_/g, " ")
    }
    // the colour as three numbers, 0 to 255
    readonly property var rgb: { const c = values[colour] || "#ffffff"; return [1, 3, 5].map(i => parseInt(c.substr(i, 2), 16)) }
    function mix(i, v) { const c = rgb.slice(); c[i] = Math.round(v); set(colour, "#" + c.map(n => ("0" + n.toString(16)).slice(-2)).join("")) }
    function lasts(sec) { return sec >= 3600 ? i18n("%1 h %2 min", Math.floor(sec / 3600), Math.round(sec % 3600 / 60)) : sec >= 60 ? i18n("%1 min", Math.round(sec / 60)) : i18n("%1 s", sec) }
    function endsAt(sec) { return Qt.formatTime(new Date(Date.now() + sec * 1000), Qt.locale().timeFormat(Locale.ShortFormat)) }

    spacing: Kirigami.Units.smallSpacing

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents.ToolButton { icon.name: "go-previous"; display: PlasmaComponents.ToolButton.IconOnly; text: i18n("Back"); onClicked: page.back() }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Kirigami.Heading { Layout.fillWidth: true; level: 4; elide: Text.ElideRight; text: page.device?.name ?? "" }
            PlasmaComponents.Label {
                Layout.fillWidth: true; font: Kirigami.Theme.smallFont; opacity: 0.7; elide: Text.ElideRight
                text: !page.online ? i18n("Not answering: off at the wall, or no WiFi") : page.device.via === "tuya" ? i18n("Through Tuya, like the phone") : i18n("Straight over your own network")
            }
        }
        PlasmaComponents.Switch {
            visible: page.main !== ""; enabled: page.online
            checked: page.online && page.values[page.main] === true
            Accessible.name: page.device?.name ?? ""
            onClicked: { const v = checked; checked = Qt.binding(() => page.online && page.values[page.main] === true); page.set(page.main, v) }
        }
    }

    component Slide: RowLayout {
        id: slide
        property string name
        property real low: 0
        property real high: 255
        property real now: 0
        property string shows: ""
        property color tint: "transparent"
        signal moved(real v)
        Layout.fillWidth: true
        Rectangle { visible: slide.tint.a > 0; width: 10; height: 10; radius: 5; color: slide.tint }
        PlasmaComponents.Label { Layout.preferredWidth: Kirigami.Units.gridUnit * 5; elide: Text.ElideRight; font.pointSize: page.fontSize; text: slide.name }
        PlasmaComponents.Slider { id: s; Layout.fillWidth: true; from: slide.low; to: slide.high; value: slide.now; onPressedChanged: if (!pressed) slide.moved(value) }
        PlasmaComponents.Label { Layout.preferredWidth: Kirigami.Units.gridUnit * 3; horizontalAlignment: Text.AlignRight; font.pointSize: page.fontSize; opacity: 0.8; text: slide.shows || Math.round(s.pressed ? s.value : slide.now) }
    }

    // ---- light ----
    Slide {
        visible: page.bright !== ""; enabled: page.online
        name: i18n("Brightness"); low: page.controls[page.bright]?.min ?? 10; high: page.controls[page.bright]?.max ?? 1000
        now: page.inColour ? Math.max(...page.rgb) / 255 * high : page.values[page.bright] ?? low
        shows: Math.round(now / high * 100) + "%"
        onMoved: v => page.set(page.bright, Math.round(v))
    }
    Slide {
        visible: page.warm !== ""; enabled: page.online
        name: i18n("White"); low: page.controls[page.warm]?.min ?? 0; high: page.controls[page.warm]?.max ?? 1000
        now: page.values[page.warm] ?? low
        shows: page.inColour ? i18n("colour") : now < high / 3 ? i18n("warm") : now > high * 2 / 3 ? i18n("cool") : i18n("neutral")
        onMoved: v => page.set(page.warm, Math.round(v))
    }
    Flow {
        visible: page.colour !== ""; enabled: page.online
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        Repeater {
            model: ["#ff0000", "#ff4000", "#ff7a00", "#ffd000", "#80ff00", "#00ff00", "#00ffd0", "#00a0ff", "#0000ff", "#8000ff", "#ff00a0", "#ff80a0"]
            Rectangle {
                required property string modelData
                width: Kirigami.Units.gridUnit * 1.4; height: width; radius: width / 2; color: modelData
                border.width: page.inColour && page.values[page.colour] === modelData ? 3 : 1; border.color: Kirigami.Theme.textColor
                TapHandler { onTapped: page.set(page.colour, parent.modelData) }
            }
        }
    }
    Repeater {
        model: page.colour !== "" ? [i18n("Red"), i18n("Green"), i18n("Blue")] : []
        Slide {
            required property string modelData
            required property int index
            enabled: page.online
            name: modelData; tint: ["#ff4040", "#30c050", "#4080ff"][index]
            now: page.rgb[index]
            onMoved: v => page.mix(index, v)
        }
    }

    // ---- timer: the device counts down by itself, then switches over ----
    ColumnLayout {
        id: timing
        visible: page.timer !== "" && page.main !== ""; enabled: page.online
        Layout.fillWidth: true
        spacing: 2
        readonly property int running: page.values[page.timer] ?? 0
        readonly property bool isOn: page.values[page.main] === true
        PlasmaComponents.Label {
            Layout.fillWidth: true; font.pointSize: page.fontSize; elide: Text.ElideRight
            text: timing.running > 0 ? (timing.isOn ? i18n("Turns off in %1, at %2", page.lasts(timing.running), page.endsAt(timing.running)) : i18n("Turns on in %1, at %2", page.lasts(timing.running), page.endsAt(timing.running)))
                                     : timing.isOn ? i18n("Turn off in...") : i18n("Turn on in...")
        }
        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: [5, 15, 30, 60, 120, 480]
                PlasmaComponents.Button {
                    required property int modelData
                    font.pointSize: page.fontSize
                    text: modelData < 60 ? i18n("%1 min", modelData) : i18np("1 hour", "%1 hours", modelData / 60)
                    onClicked: page.set(page.timer, modelData * 60)
                }
            }
            PlasmaComponents.Button { visible: timing.running > 0; font.pointSize: page.fontSize; icon.name: "dialog-cancel"; text: i18n("Stop timer"); onClicked: page.set(page.timer, 0) }
        }
    }

    // ---- everything else it has ----
    Repeater {
        model: page.switches
        RowLayout {
            required property string modelData
            Layout.fillWidth: true
            enabled: page.online
            PlasmaComponents.Label { Layout.fillWidth: true; font.pointSize: page.fontSize; text: page.title(parent.modelData) }
            PlasmaComponents.Switch {
                checked: page.values[parent.modelData] === true
                Accessible.name: page.title(parent.modelData)
                onClicked: { const c = parent.modelData, v = checked; checked = Qt.binding(() => page.values[c] === true); page.set(c, v) }
            }
        }
    }
    Repeater {
        model: page.choices
        RowLayout {
            id: pick
            required property string modelData
            readonly property var range: page.controls[modelData]?.range ?? []
            Layout.fillWidth: true
            enabled: page.online
            PlasmaComponents.Label { Layout.fillWidth: true; font.pointSize: page.fontSize; elide: Text.ElideRight; text: page.title(pick.modelData) }
            PlasmaComponents.ComboBox {
                font.pointSize: page.fontSize
                model: pick.range.map(v => page.choice(pick.modelData, v))
                currentIndex: pick.range.indexOf(page.values[pick.modelData])
                onActivated: i => page.set(pick.modelData, pick.range[i])
            }
        }
    }
    Repeater {
        model: page.numbers
        Slide {
            required property string modelData
            readonly property var c: page.controls[modelData] ?? ({})
            enabled: page.online
            name: page.title(modelData); low: c.min ?? 0; high: c.max ?? 100; now: page.values[modelData] ?? low
            shows: +(now / Math.pow(10, c.scale ?? 0)).toFixed(2) + (c.unit ? " " + c.unit : "")
            onMoved: v => page.set(modelData, Math.round(v))
        }
    }
    GridLayout {
        visible: page.readings.length > 0
        columns: 2
        Layout.fillWidth: true
        rowSpacing: 1
        Repeater {
            model: page.readings.reduce((l, c) => l.concat([page.title(c), page.values[c] + (page.controls[c].unit ? " " + page.controls[c].unit : "")]), [])
            PlasmaComponents.Label { required property string modelData; required property int index; Layout.fillWidth: index % 2 === 0; font.pointSize: page.fontSize; opacity: index % 2 ? 1 : 0.7; text: modelData }
        }
    }
    PlasmaComponents.Label {
        visible: page.colour !== "" || page.timer !== ""
        Layout.fillWidth: true; wrapMode: Text.WordWrap; font: Kirigami.Theme.smallFont; opacity: 0.6
        text: i18n("Weekly schedules and moving scenes: make them in the Smart Life app. A scene saved as a Tap-to-Run shows up under Buttons.")
    }
    PlasmaComponents.Button { icon.name: "list-remove"; font.pointSize: page.fontSize; text: i18n("Take out of the widget"); onClicked: page.leaveOut() }
    Item { Layout.fillHeight: true }
}

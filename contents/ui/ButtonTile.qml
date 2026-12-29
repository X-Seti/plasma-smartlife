/*
 * X-Seti - Dec 2026 - SmartLife Controller: one Tap-to-Run button
 * this belongs in contents/ui/ButtonTile.qml - Version: 3
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Functions - flash

MouseArea {
    id: tile

    property string name
    property color tint
    property string icon
    property bool busy: false
    property bool away: false            // everything it switches is off at the wall
    property string note: ""
    property int size: 64                // of the icon, in pixels
    property string look: "square"       // square (as on the phone), round, soft, plain or mono
    property int fontSize: 9
    property int lines: 2                // for the name
    signal pressed_()
    signal edit()

    readonly property bool filled: look === "square" || look === "round"
    readonly property color ink: filled ? "white" : look === "mono" ? Kirigami.Theme.textColor : tint

    function flash(good) { mark.good = good; mark.opacity = 1; fade.restart() }

    opacity: away ? 0.35 : 1               // it can still be pressed
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: mouse => mouse.button === Qt.RightButton ? edit() : pressed_()
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: pressed_()
    PlasmaComponents.ToolTip { text: (label.truncated ? [tile.name] : []).concat(tile.note || []).join("\n"); visible: tile.containsMouse && text !== ""; delay: 600 }

    Rectangle {
        id: square
        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
        width: Math.min(tile.size, tile.width - Kirigami.Units.smallSpacing * 2)
        height: width
        radius: tile.look === "round" ? width / 2 : width * 0.22
        color: tile.filled ? (tile.containsMouse ? Qt.lighter(tile.tint, 1.12) : tile.tint)
             : Qt.alpha(tile.ink, (tile.look === "soft" ? 0.2 : 0) + (tile.containsMouse ? 0.12 : 0))
        scale: tile.pressed ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: 80 } }
        Kirigami.Icon {
            anchors.centerIn: parent
            // with nothing behind it, the picture can fill the space
            width: Math.round(parent.width * (tile.filled || tile.look === "soft" ? 0.5 : 0.8)); height: width
            source: Qt.resolvedUrl("../icons/" + tile.icon + ".svg")
            isMask: true
            color: tile.ink
            opacity: tile.busy ? 0.35 : 1 - mark.opacity
        }
        PlasmaComponents.BusyIndicator { anchors.centerIn: parent; visible: tile.busy; running: visible }
        Text {
            id: mark
            property bool good: true
            anchors.centerIn: parent
            text: good ? "✓" : "✕"
            color: tile.ink; font.pixelSize: parent.width * 0.5; font.bold: true
            opacity: 0
            SequentialAnimation { id: fade; PauseAnimation { duration: 700 } NumberAnimation { target: mark; property: "opacity"; to: 0; duration: 300 } }
        }
    }
    // A name wider than the icon goes onto a second line. The longest word is never cut to do that,
    // if there's room for it between the buttons.
    TextMetrics {
        id: longest
        font: label.font
        text: tile.name.split(/\s+/).reduce((a, b) => b.length > a.length ? b : a, "")
    }
    TextMetrics { id: whole; font: label.font; text: tile.name }
    PlasmaComponents.Label {
        id: label
        readonly property real room: tile.width - Kirigami.Units.smallSpacing
        readonly property real narrow: Math.max(square.width, Math.ceil(longest.advanceWidth) + 2)
        anchors { top: square.bottom; topMargin: Kirigami.Units.smallSpacing; horizontalCenter: parent.horizontalCenter }
        width: tile.lines === 1 || whole.advanceWidth > narrow * 1.6 ? room : Math.min(room, narrow)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignTop
        wrapMode: tile.lines === 1 ? Text.NoWrap : Text.WordWrap
        maximumLineCount: tile.lines
        elide: Text.ElideRight
        font.pointSize: tile.fontSize
        text: tile.name
    }
}

/*
 * X-Seti - Dec 2026 - SmartLife Controller: settings - how the buttons look
 * this belongs in contents/ui/ConfigLook.qml - Version: 2
 */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property alias cfg_tileSize: size.value
    property alias cfg_fontSize: letters.value
    property string cfg_tileStyle
    property int cfg_nameLines
    property string cfg_offWall

    ColumnLayout {
        Kirigami.FormLayout {
            Layout.fillWidth: true
            RowLayout {
                Kirigami.FormData.label: i18n("Icon size:")
                QQC2.Slider { id: size; from: 32; to: 128; stepSize: 4; snapMode: QQC2.Slider.SnapAlways; Layout.preferredWidth: Kirigami.Units.gridUnit * 12 }
                QQC2.Label { text: i18n("%1 px", size.value) }
            }
            QQC2.ComboBox {
                Kirigami.FormData.label: i18n("Icon style:")
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                textRole: "text"; valueRole: "value"
                model: [
                    { text: i18n("Squares, as on the phone"), value: "square" },
                    { text: i18n("Circles"), value: "round" },
                    { text: i18n("Soft: pale squares"), value: "soft" },
                    { text: i18n("Just the picture, in colour"), value: "plain" },
                    { text: i18n("Just the picture, in the theme's colour"), value: "mono" }
                ]
                currentIndex: Math.max(0, model.findIndex(m => m.value === page.cfg_tileStyle))
                onActivated: page.cfg_tileStyle = currentValue
            }
            RowLayout {
                Kirigami.FormData.label: i18n("Text size:")
                QQC2.Slider { id: letters; from: 6; to: 24; stepSize: 1; snapMode: QQC2.Slider.SnapAlways; Layout.preferredWidth: Kirigami.Units.gridUnit * 12 }
                QQC2.Label { text: i18n("%1 pt", letters.value) }
            }
            QQC2.CheckBox {
                Kirigami.FormData.label: i18n("Names:")
                text: i18n("Use two lines when a name is wider than its icon")
                checked: page.cfg_nameLines !== 1
                onToggled: page.cfg_nameLines = checked ? 2 : 1
            }
            QQC2.ComboBox {
                Kirigami.FormData.label: i18n("Off at the wall:")
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                textRole: "text"; valueRole: "value"
                model: [
                    { text: i18n("Dim its button"), value: "dim" },
                    { text: i18n("Show it as usual"), value: "normal" },
                    { text: i18n("Hide it until it's back"), value: "hide" }
                ]
                currentIndex: Math.max(0, model.findIndex(m => m.value === page.cfg_offWall))
                onActivated: page.cfg_offWall = currentValue
            }
        }
        // how it will look
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Kirigami.Units.largeSpacing
            implicitWidth: sample.width + Kirigami.Units.gridUnit * 2; implicitHeight: sample.height + Kirigami.Units.gridUnit * 2
            radius: Kirigami.Units.cornerRadius
            color: Kirigami.Theme.alternateBackgroundColor
            Row {
                id: sample
                anchors.centerIn: parent
                FontMetrics { id: metrics; font.pointSize: page.cfg_fontSize }
                Repeater {
                    model: [ { n: i18n("Bedroom Light"), c: "#64a992", i: "tap" }, { n: i18n("Hallway Bright"), c: "#7d88ca", i: "sun" }, { n: i18n("All Lights Off"), c: "#22b0a9", i: "off" } ]
                    ButtonTile {
                        required property var modelData
                        width: Math.max(page.cfg_tileSize + Kirigami.Units.largeSpacing * 2, metrics.height * 3)
                        height: page.cfg_tileSize + Math.ceil(metrics.lineSpacing) * page.cfg_nameLines + Kirigami.Units.smallSpacing
                        name: modelData.n; tint: modelData.c; icon: modelData.i
                        size: page.cfg_tileSize; look: page.cfg_tileStyle; fontSize: page.cfg_fontSize; lines: page.cfg_nameLines
                    }
                }
            }
        }
        QQC2.Label { Layout.alignment: Qt.AlignHCenter; opacity: 0.7; text: i18n("Right-click a button in the widget to change its own colour and picture.") }
    }
}

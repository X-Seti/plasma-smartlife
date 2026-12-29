/*
 * X-Seti - Dec 2026 - SmartLife Controller: the pages of the settings window
 * this belongs in contents/config/config.qml - Version: 1
 */
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory { name: i18n("Look"); icon: "preferences-desktop-icons"; source: "ConfigLook.qml" }
    ConfigCategory { name: i18n("Devices and buttons"); icon: "org.mooheda.smartlife"; source: "ConfigItems.qml" }
}

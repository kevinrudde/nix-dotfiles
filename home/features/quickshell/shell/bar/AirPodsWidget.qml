import qs
import qs.popups
import qs.services
import qs.widgets

// Battery of the AirPods, shown only while they are connected; the popup has
// noise control and the other settings. See AirPods.qml.
Pill {
    id: root

    required property var barScreen

    text: Theme.iconHeadphones + (AirPods.level >= 0 ? "  " + AirPods.level + "%" : "")
    fontSize: Theme.fontSizeNormal
    foreground: AirPods.level >= 0 && AirPods.level <= 20 ? Theme.danger : Theme.primary
    horizontalPadding: Theme.pillPadIcon
    tooltip: AirPods.name + AirPods.parts().map(part => "\n" + AirPods.partLabel(part) + " " + AirPods.battery[part] + "%").join("")

    onClicked: Popups.toggle("airpods", root.barScreen)

    AirPodsPopup {
        anchorItem: root
        popupScreen: root.barScreen
    }
}

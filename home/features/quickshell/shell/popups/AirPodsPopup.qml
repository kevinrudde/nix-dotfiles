import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.widgets

// Battery, noise control and settings for the connected AirPods; every action
// goes to the tuxpods daemon, see AirPods.qml.
BarPopup {
    id: root

    popupName: "airpods"
    body: surface

    PopupSurface {
        id: surface

        surfaceWidth: 340

        RowLayout {
            width: parent.width
            spacing: 10

            StyledText {
                text: Theme.iconHeadphones
                color: Theme.primary
                font.pixelSize: Theme.fontSizeDisplay
            }

            StyledText {
                Layout.fillWidth: true
                text: AirPods.name
                elide: Text.ElideRight
                font.pixelSize: Theme.fontSizeLarge
            }
        }

        Divider {}

        Column {
            width: parent.width
            spacing: Theme.popupSpacing

            Caption {
                width: parent.width
                label: "Battery"
            }

            Repeater {
                model: AirPods.parts()

                delegate: RowLayout {
                    id: batteryRow

                    required property string modelData

                    width: parent.width
                    spacing: Theme.popupSpacing

                    StyledText {
                        Layout.preferredWidth: 56
                        text: AirPods.partLabel(batteryRow.modelData)
                        color: Theme.muted
                        font.bold: false
                    }

                    ProgressBar {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        percent: AirPods.battery[batteryRow.modelData]
                        fillColor: AirPods.battery[batteryRow.modelData] <= 20 ? Theme.danger : Theme.success
                    }

                    StyledText {
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        text: AirPods.battery[batteryRow.modelData] + "%" + (AirPods.charging[batteryRow.modelData] ? " " + Theme.iconBatteryCharging : "")
                    }
                }
            }
        }

        Divider {}

        Column {
            width: parent.width
            spacing: Theme.popupSpacing

            Caption {
                width: parent.width
                label: "Noise control"
            }

            RowLayout {
                width: parent.width
                spacing: 6

                Repeater {
                    model: AirPods.noiseModes

                    delegate: Chip {
                        required property var modelData

                        Layout.fillWidth: true
                        text: modelData.label
                        selected: AirPods.noise === modelData.key
                        onClicked: AirPods.setNoise(modelData.key)
                    }
                }
            }
        }

        Divider {}

        Column {
            width: parent.width
            spacing: Theme.popupSpacing

            Caption {
                width: parent.width
                label: "Settings"
            }

            Repeater {
                model: AirPods.toggles

                delegate: RowLayout {
                    id: toggleRow

                    required property var modelData

                    width: parent.width
                    spacing: Theme.popupSpacing

                    StyledText {
                        Layout.fillWidth: true
                        text: toggleRow.modelData.label
                        elide: Text.ElideRight
                        font.bold: false
                    }

                    Switch {
                        checked: !!AirPods.settings[toggleRow.modelData.key]
                        onToggled: value => AirPods.setEnabled(toggleRow.modelData.key, value)
                    }
                }
            }
        }
    }
}

import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick

MaterialSymbol {
    id: root

    text: "usb"
    iconSize: Appearance.font.pixelSize.larger
    fill: 1
    color: Appearance.colors.colOnLayer0

    Rectangle {
        id: countBadge
        anchors {
            right: parent.right
            top: parent.top
        }
        radius: Appearance.rounding.full
        color: Appearance.colors.colOnLayer0
        z: 1

        implicitHeight: Math.max(countText.implicitWidth, countText.implicitHeight) + 2
        implicitWidth: implicitHeight

        StyledText {
            id: countText
            anchors.centerIn: parent
            text: Usb.deviceCount
            font.pixelSize: Appearance.font.pixelSize.smallest
            font.weight: Font.DemiBold
            color: Appearance.colors.colLayer0
        }
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    StyledToolTip {
        text: Usb.tooltipText
        extraVisibleCondition: hoverArea.containsMouse
    }
}

import QtQuick
import QtQuick.Controls

// A small setting that is on or off, or one of a few to pick from.
Rectangle {
    id: chip
    property string text
    property string hint: ""
    property bool on: false
    signal clicked()

    implicitWidth: label.implicitWidth + 20
    implicitHeight: 28
    radius: theme.radius
    color: on ? Qt.alpha(theme.accent, 0.22) : mouse.containsMouse ? Qt.alpha(theme.foreground, 0.08) : "transparent"
    border.color: on ? theme.accent : Qt.alpha(theme.foreground, 0.22)
    ToolTip.visible: mouse.containsMouse && hint !== ""
    ToolTip.delay: 500
    ToolTip.text: hint

    Label {
        id: label
        anchors.centerIn: parent
        text: chip.text
        font.pixelSize: 12
        color: theme.foreground
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.clicked()
    }
}

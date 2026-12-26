import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

// A button in the desktop's corners, whose caption reads on any accent.
Button {
    id: button
    property bool primary: false
    property string hint: ""

    focusPolicy: Qt.NoFocus
    highlighted: primary
    flat: !primary
    implicitHeight: 38
    topInset: 0
    bottomInset: 0
    leftPadding: 10
    rightPadding: 10
    font.pixelSize: 13
    font.capitalization: Font.MixedCase
    Material.roundedScale: theme.radius
    ToolTip.visible: hovered && hint !== ""
    ToolTip.delay: 500
    ToolTip.text: hint

    contentItem: Label {
        text: button.text
        font: button.font
        opacity: button.enabled ? 1 : 0.5
        color: button.primary && button.enabled ? theme.accentForeground : theme.foreground
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}

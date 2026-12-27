import QtQuick
import QtQuick.Controls

// A button with round ends, as on X: filled for the one that posts, outlined
// or bare for the rest. Round whatever the desktop's corners are, on purpose.
AbstractButton {
    id: button
    property string hint: ""
    property bool filled: false
    property bool outlined: false
    readonly property color tint: filled ? theme.background : theme.accent

    focusPolicy: Qt.NoFocus
    implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
    implicitHeight: filled ? 36 : 28
    leftPadding: filled ? 16 : 11
    rightPadding: leftPadding
    opacity: enabled ? 1 : 0.5
    font.pixelSize: filled ? 15 : 13
    font.bold: true
    Accessible.name: text
    ToolTip.visible: hovered && hint !== ""
    ToolTip.delay: 500
    ToolTip.text: hint
    HoverHandler { cursorShape: Qt.PointingHandCursor }

    background: Rectangle {
        radius: height / 2
        color: button.filled ? Qt.alpha(theme.foreground, button.hovered ? 0.88 : 1)
                             : button.hovered ? Qt.alpha(theme.accent, 0.12) : "transparent"
        border.width: button.outlined ? 1 : 0
        border.color: Qt.alpha(theme.foreground, 0.3)
    }
    contentItem: Label {
        text: button.text
        font: button.font
        color: button.tint
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}

import QtQuick
import QtQuick.Controls

// A button with round ends, as on X: filled for the one that posts, outlined
// or bare for the rest. Round whatever the desktop's corners are, on purpose.
AbstractButton {
    id: button
    property string hint: ""
    property bool filled: false
    property bool outlined: false
    readonly property color tint: filled ? theme.background : theme.light ? theme.foreground : theme.accent

    focusPolicy: Qt.TabFocus
    Keys.onShortcutOverride: event => {
        if (visualFocus && event.key === Qt.Key_Space)
            event.accepted = true
    }
    // Only explicit keyboard focus may activate an action with Enter.
    Keys.onReturnPressed: event => {
        if (visualFocus && !event.isAutoRepeat && !event.modifiers)
            click()
    }
    Keys.onEnterPressed: event => {
        if (visualFocus && !event.isAutoRepeat && !(event.modifiers & ~Qt.KeypadModifier))
            click()
    }
    implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
    implicitHeight: Math.max(filled ? 36 : 28, contentItem.implicitHeight + 8)
    leftPadding: filled ? 14 : 9
    rightPadding: leftPadding
    opacity: enabled ? 1 : 0.5
    font.pixelSize: theme.textSize + (filled ? 3 : 1)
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
        border.width: button.visualFocus ? 2 : button.outlined ? 1 : 0
        border.color: button.visualFocus ? theme.accent : Qt.alpha(theme.foreground, 0.35)
    }
    contentItem: Label {
        text: button.text
        font: button.font
        color: button.tint
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}

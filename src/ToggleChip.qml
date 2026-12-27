import QtQuick
import QtQuick.Controls

// The same compact control serves presets, toggles and secondary actions.
AbstractButton {
    id: chip
    property string hint: ""
    property bool on: false

    implicitWidth: label.implicitWidth + 20
    implicitHeight: Math.max(28, label.implicitHeight + 10)
    focusPolicy: Qt.TabFocus
    opacity: enabled ? 1 : 0.55
    Accessible.name: text
    Accessible.description: hint
    Accessible.checked: on
    ToolTip.visible: (hovered || visualFocus) && hint !== ""
    ToolTip.delay: 500
    ToolTip.text: hint
    HoverHandler { cursorShape: Qt.PointingHandCursor }

    // Space activates a keyboard-focused control. A mouse click should leave
    // Space available as the window's draft shortcut.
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

    background: Rectangle {
        radius: theme.radius
        color: chip.on ? Qt.alpha(theme.accent, 0.18)
                       : chip.hovered || chip.visualFocus ? Qt.alpha(theme.foreground, 0.09) : "transparent"
        border.width: chip.visualFocus ? 2 : 1
        border.color: chip.visualFocus ? theme.foreground : chip.on ? theme.accent : Qt.alpha(theme.foreground, 0.3)
    }
    contentItem: Label {
        id: label
        text: chip.text
        font.pixelSize: theme.textSize
        color: theme.foreground
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}

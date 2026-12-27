import QtQuick
import QtQuick.Controls
import QtQuick.Shapes

// A round button with a line drawing, 24 by 24, like the ones under a post on X.
AbstractButton {
    id: button
    property string path
    property string hint: ""
    property bool on: true
    property color tint: on ? theme.accent : Qt.alpha(theme.foreground, 0.55)
    property color fill: hovered ? Qt.alpha(tint, 0.14) : "transparent"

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
    implicitWidth: 34
    implicitHeight: 34
    opacity: enabled ? 1 : 0.4
    Accessible.name: text
    ToolTip.visible: hovered
    ToolTip.delay: 500
    ToolTip.text: hint || text
    HoverHandler { cursorShape: Qt.PointingHandCursor }

    background: Rectangle {
        radius: width / 2
        color: button.fill
        border.width: button.visualFocus ? 2 : 0
        border.color: theme.foreground
    }
    contentItem: Item {
        Shape {
            anchors.centerIn: parent
            width: 24
            height: 24
            scale: button.width / 42
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 2
                strokeColor: button.tint
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: button.path }
            }
        }
    }
}

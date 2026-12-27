import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Popup {
    id: help
    anchors.centerIn: Overlay.overlay
    width: Math.min(620, parent ? parent.width - 48 : 620)
    height: Math.min(parent ? parent.height - 48 : 620, keys.implicitHeight + header.implicitHeight + 54)
    modal: true
    focus: true
    padding: 20
    Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.5) }
    background: Rectangle {
        color: theme.background
        border.color: Qt.alpha(theme.foreground, 0.3)
        radius: theme.radius
    }
    onOpened: {
        page.contentY = 0
        page.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    contentItem: ColumnLayout {
        spacing: 14
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            id: header
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                text: qsTr("Keyboard shortcuts")
                font.pixelSize: theme.textSize + 6
                font.bold: true
            }
            ToggleChip { text: qsTr("Close"); onClicked: help.close() }
        }
        Flickable {
            id: page
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            activeFocusOnTab: true
            contentWidth: width
            contentHeight: keys.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            function scrollBy(offset) {
                contentY = Math.max(0, Math.min(contentHeight - height, contentY + offset))
            }
            Keys.onUpPressed: scrollBy(-32)
            Keys.onDownPressed: scrollBy(32)
            Keys.onPressed: event => {
                if (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
                    scrollBy(event.key === Qt.Key_PageDown ? height : -height)
                    event.accepted = true
                }
            }
            ColumnLayout {
                id: keys
                width: page.width - 12
                spacing: 5
                Repeater {
                    model: [
                        { keys: "1  2  3", action: qsTr("Today, last 7 days, last 30 days") },
                        { keys: "← → ↑ ↓", action: qsTr("Move over the map, with Shift to select more") },
                        { keys: "F", action: qsTr("Focus the list, and Esc to leave") },
                        { keys: "↑ ↓  Space", action: qsTr("Move through the list and toggle an item") },
                        { keys: "Shift+Space", action: qsTr("Toggle this repository") },
                        { keys: "P", action: qsTr("Show or hide private repos") },
                        { keys: "Space", action: qsTr("Write a draft from what is ticked") },
                        { keys: "A", action: qsTr("Ask Claude for a draft") },
                        { keys: "D", action: qsTr("Ask Codex for a draft") },
                        { keys: "S", action: qsTr("Switch the style of the draft") },
                        { keys: "E", action: qsTr("Edit the post, and Esc to stop") },
                        { keys: "Ctrl+Z  Ctrl+Shift+Z", action: qsTr("Undo and redo") },
                        { keys: "L", action: qsTr("Link on or off") },
                        { keys: "M", action: qsTr("Map picture on or off") },
                        { keys: "C", action: qsTr("Copy the text") },
                        { keys: "I", action: qsTr("Copy the map picture") },
                        { keys: "Shift+I", action: qsTr("Save the map picture") },
                        { keys: "Ctrl+Enter", action: qsTr("Open the post in X") },
                        { keys: "H", action: qsTr("Earlier posts") },
                        { keys: "R", action: qsTr("Read GitHub again") },
                        { keys: "?", action: qsTr("Show or hide the shortcuts") },
                        { keys: "Q", action: qsTr("Quit") }
                    ]
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 14
                        Label {
                            Layout.preferredWidth: Math.max(155, theme.textSize * 12)
                            text: modelData.keys
                            color: theme.light ? theme.foreground : theme.accent
                            font.pixelSize: theme.textSize + 1
                            font.bold: true
                            wrapMode: Text.Wrap
                        }
                        Label {
                            Layout.fillWidth: true
                            text: modelData.action
                            font.pixelSize: theme.textSize + 1
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }
    }
}

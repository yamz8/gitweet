import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Popup {
    id: help
    anchors.centerIn: Overlay.overlay
    modal: true
    focus: true
    padding: 24
    background: Rectangle {
        color: theme.background
        border.color: theme.colors.selection
        radius: theme.radius
    }

    contentItem: ColumnLayout {
        spacing: 8
        // A popup is not an Item and doesn't inherit the window's
        // mirroring, so its content opts in.
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        Repeater {
            model: [
                { keys: "Space", action: qsTr("Write a draft from what is ticked") },
                { keys: "A", action: qsTr("Ask Claude for a draft") },
                { keys: "S", action: qsTr("Switch the style of the draft") },
                { keys: "E", action: qsTr("Edit the post, and Esc to stop") },
                { keys: "Ctrl+Enter", action: qsTr("Open the post in X") },
                { keys: "C", action: qsTr("Copy the text") },
                { keys: "I", action: qsTr("Copy the map picture") },
                { keys: "Shift+I", action: qsTr("Save the map picture") },
                { keys: "Ctrl+Z  Ctrl+Shift+Z", action: qsTr("Undo and redo") },
                { keys: "1  2  3", action: qsTr("Today, last 7 days, last 30 days") },
                { keys: "← → ↑ ↓", action: qsTr("Move over the map, with Shift to select more") },
                { keys: "P", action: qsTr("Show or hide private repos") },
                { keys: "L", action: qsTr("Link on or off") },
                { keys: "M", action: qsTr("Map picture on or off") },
                { keys: "H", action: qsTr("Earlier posts") },
                { keys: "R", action: qsTr("Read GitHub again") },
                { keys: "?", action: qsTr("Show or hide the shortcuts") },
                { keys: "Q", action: qsTr("Quit") }
            ]
            delegate: RowLayout {
                required property var modelData
                spacing: 24
                Label {
                    Layout.preferredWidth: 160
                    text: modelData.keys
                    color: theme.accent
                    font.bold: true
                }
                Label { text: modelData.action }
            }
        }
    }
}

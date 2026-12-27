import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The original date range belongs to the text, even after restarting the app.
Popup {
    id: popup
    signal reuse(var entry)

    anchors.centerIn: Overlay.overlay
    width: Math.min(620, parent ? parent.width - 48 : 620)
    height: Math.min(520, parent ? parent.height - 48 : 520)
    modal: true
    focus: true
    padding: 20
    Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.5) }
    background: Rectangle {
        color: theme.background
        border.color: Qt.alpha(theme.foreground, 0.3)
        radius: theme.radius
    }

    // GitHub dates have no time zone. Parse as a calendar date, so an ISO
    // date does not shift to the previous day for a user west of UTC.
    function dates(from, to) {
        if (!translator.language || !from || !to)
            return ""
        const start = Date.fromLocaleDateString(Qt.locale("en_US"), from, "yyyy-MM-dd")
        const end = Date.fromLocaleDateString(Qt.locale("en_US"), to, "yyyy-MM-dd")
        if (isNaN(start) || isNaN(end))
            return ""
        const first = start.toLocaleDateString(Qt.locale(), Locale.ShortFormat)
        return from === to ? first : first + " – " + end.toLocaleDateString(Qt.locale(), Locale.ShortFormat)
    }
    onOpened: {
        list.currentIndex = list.count ? 0 : -1
        list.positionViewAtBeginning()
        if (list.count)
            list.forceActiveFocus(Qt.ShortcutFocusReason)
        else
            closeButton.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    contentItem: ColumnLayout {
        spacing: 14
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                text: qsTr("Earlier posts")
                font.pixelSize: theme.textSize + 6
                font.bold: true
            }
            ToggleChip { id: closeButton; text: qsTr("Close"); onClicked: popup.close() }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            ListView {
                id: list
                objectName: "history"
                anchors.fill: parent
                clip: true
                spacing: 8
                model: backend.history
                activeFocusOnTab: count > 0
                highlightMoveDuration: 0
                ScrollBar.vertical: ScrollBar {}
                Keys.onReturnPressed: if (currentIndex >= 0) popup.reuse(backend.history[currentIndex])
                Keys.onEnterPressed: if (currentIndex >= 0) popup.reuse(backend.history[currentIndex])
                delegate: Rectangle {
                    id: entry
                    required property var modelData
                    required property int index
                    width: ListView.view.width - 12
                    height: body.implicitHeight + 24
                    radius: theme.radius
                    color: Qt.alpha(theme.foreground, 0.05)
                    border.color: ListView.isCurrentItem && list.activeFocus ? theme.accent : "transparent"
                    ColumnLayout {
                        id: body
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 10
                        Label {
                            Layout.fillWidth: true
                            text: popup.dates(entry.modelData.from, entry.modelData.to)
                            visible: text !== ""
                            font.pixelSize: theme.textSize + 1
                            font.bold: true
                        }
                        Label {
                            Layout.fillWidth: true
                            text: entry.modelData.text
                            textFormat: Text.PlainText
                            font.pixelSize: theme.textSize + 1
                            wrapMode: Text.Wrap
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Label {
                                Layout.fillWidth: true
                                text: translator.language && new Date(entry.modelData.at).toLocaleString(Qt.locale(), Locale.ShortFormat)
                                font.pixelSize: theme.textSize
                                opacity: 0.85
                                elide: Text.ElideRight
                            }
                            ToggleChip {
                                text: qsTr("Remove")
                                onClicked: backend.forget(entry.index)
                            }
                            ToggleChip {
                                objectName: "reuseButton"
                                text: qsTr("Use again")
                                onClicked: popup.reuse(entry.modelData)
                            }
                        }
                    }
                }
            }
            Label {
                anchors.centerIn: parent
                width: parent.width - 48
                visible: list.count === 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                opacity: 0.9
                font.pixelSize: theme.textSize + 1
                text: qsTr("Posts you open in X are kept here.")
            }
        }
    }
}

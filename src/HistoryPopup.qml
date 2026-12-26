import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The posts opened in X so far. Whether each was sent is between the user and X.
Popup {
    id: popup
    signal reuse(string text)

    anchors.centerIn: Overlay.overlay
    width: Math.min(620, parent ? parent.width - 48 : 620)
    height: Math.min(520, parent ? parent.height - 48 : 520)
    modal: true
    focus: true
    padding: 20
    background: Rectangle {
        color: theme.background
        border.color: theme.colors.selection
        radius: theme.radius
    }

    contentItem: ColumnLayout {
        spacing: 12
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        Label {
            Layout.fillWidth: true
            text: qsTr("Earlier posts")
            font.pixelSize: 18
            font.bold: true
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
                ScrollBar.vertical: ScrollBar {}
                delegate: Rectangle {
                    id: entry
                    required property var modelData
                    required property int index
                    width: ListView.view.width - 12
                    height: body.implicitHeight + 24
                    radius: theme.radius
                    color: Qt.alpha(theme.foreground, 0.05)
                    ColumnLayout {
                        id: body
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 8
                        Label {
                            Layout.fillWidth: true
                            text: entry.modelData.text
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            wrapMode: Text.Wrap
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Label {
                                Layout.fillWidth: true
                                text: translator.language && new Date(entry.modelData.at).toLocaleString(Qt.locale(), Locale.ShortFormat)
                                font.pixelSize: 12
                                opacity: 0.65
                                elide: Text.ElideRight
                            }
                            ToggleChip { text: qsTr("Remove"); onClicked: backend.forget(entry.index) }
                            ToggleChip { text: qsTr("Use again"); onClicked: popup.reuse(entry.modelData.text) }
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
                opacity: 0.7
                text: qsTr("Posts you open in X are kept here.")
            }
        }
    }
}

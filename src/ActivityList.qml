import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The work in the selected days. What is ticked is what the post is about.
ColumnLayout {
    id: pane
    spacing: 10

    function kindName(kind) {
        return { release: qsTr("Release"), repo: qsTr("New repo"), merged: qsTr("Merged"), pr: qsTr("Pull request"),
                 issue: qsTr("Issue"), commit: qsTr("Commit") }[kind] || kind
    }
    function kindColor(kind) {
        return { release: theme.colors.yellow, repo: theme.colors.cyan, merged: theme.colors.magenta,
                 pr: theme.colors.green, issue: theme.colors.orange }[kind] || theme.foreground
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Label {
            objectName: "ticked"
            Layout.fillWidth: true
            text: qsTr("%1 of %2 ticked").arg(backend.activity.selectedCount.toLocaleString(Qt.locale(), 'f', 0))
                                         .arg(backend.activity.count.toLocaleString(Qt.locale(), 'f', 0))
            font.pixelSize: 13
            elide: Text.ElideRight
        }
        ToggleChip {
            text: backend.activity.selectedCount ? qsTr("Untick all") : qsTr("Tick all")
            visible: backend.activity.count > 0
            onClicked: backend.activity.selectAll(backend.activity.selectedCount === 0)
        }
        ToggleChip {
            objectName: "privateChip"
            text: qsTr("Private repos")
            hint: qsTr("Show work in private repositories. It starts unticked.")
            on: backend.showPrivate
            onClicked: backend.showPrivate = !backend.showPrivate
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        ListView {
            id: list
            objectName: "activity"
            anchors.fill: parent
            clip: true
            model: backend.activity
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}

            section.property: "repo"
            section.delegate: Item {
                required property string section
                width: ListView.view.width
                height: 34
                Label {
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    anchors.rightMargin: 14
                    anchors.bottomMargin: 4
                    verticalAlignment: Text.AlignBottom
                    text: parent.section
                    font.pixelSize: 13
                    font.bold: true
                    elide: Text.ElideRight
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.activity.toggleRepo(parent.section)
                }
            }

            delegate: Rectangle {
                id: row
                required property int index
                required property string kind
                required property string title
                required property string url
                required property bool isPrivate
                required property bool selected
                width: ListView.view.width
                height: 32
                radius: Math.min(4, theme.radius)
                color: mouse.containsMouse ? Qt.alpha(theme.foreground, 0.07) : "transparent"

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: backend.activity.toggle(row.index)
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    anchors.rightMargin: 14
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        radius: Math.min(4, theme.radius)
                        color: row.selected ? theme.accent : "transparent"
                        border.color: row.selected ? theme.accent : Qt.alpha(theme.foreground, 0.4)
                        Label {
                            anchors.centerIn: parent
                            visible: row.selected
                            text: "✓"
                            font.pixelSize: 12
                            font.bold: true
                            color: theme.accentForeground
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: row.title
                        textFormat: Text.PlainText
                        font.pixelSize: 13
                        elide: Text.ElideRight
                        opacity: row.selected ? 1 : 0.65
                    }
                    Label {
                        visible: row.isPrivate
                        text: qsTr("Private")
                        font.pixelSize: 11
                        color: theme.colors.red
                    }
                    Label {
                        visible: row.kind !== "commit"
                        text: pane.kindName(row.kind)
                        font.pixelSize: 11
                        color: pane.kindColor(row.kind)
                    }
                }
            }
        }

        Label {
            anchors.centerIn: parent
            width: parent.width - 48
            visible: backend.activity.count === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            opacity: 0.7
            text: backend.activityLoading || backend.loading ? qsTr("Reading GitHub…")
                : backend.showPrivate ? qsTr("Nothing here. Pick other days on the map.")
                : qsTr("Nothing public here. Pick other days, or show private repos.")
        }
    }

    Label {
        Layout.fillWidth: true
        visible: backend.commitTotal > backend.commitsShown && backend.commitsShown > 0
        text: qsTr("The newest %1 of %2 commits. Pick fewer days to see the rest.")
            .arg(backend.commitsShown.toLocaleString(Qt.locale(), 'f', 0))
            .arg(backend.commitTotal.toLocaleString(Qt.locale(), 'f', 0))
        font.pixelSize: 12
        wrapMode: Text.Wrap
        opacity: 0.7
    }
}

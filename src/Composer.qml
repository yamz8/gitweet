import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Shapes
import Gitweet

// The post, laid out as it will look on X.
Rectangle {
    id: composer
    property alias editor: field
    property alias card: mapCard
    readonly property int remaining: backend.limit - backend.draftLength
    signal posted()
    signal copied()

    color: theme.colors.lighter_background || Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.05))
    border.color: Qt.alpha(theme.foreground, 0.14)
    radius: theme.radius

    // Goes in through the document, so undo brings back what was there.
    function replace(text) {
        field.remove(0, field.length)
        field.insert(0, text)
        field.cursorPosition = 0
    }
    function post() {
        if (backend.draft.trim() === "")
            return
        if (backend.attachMap)
            mapCard.copy()
        backend.post()
        composer.posted()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        Flow {
            id: options
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [{ id: "shipped", name: qsTr("Shipped list") }, { id: "short", name: qsTr("One thing") },
                        { id: "numbers", name: qsTr("Numbers") }]
                delegate: ToggleChip {
                    required property var modelData
                    text: modelData.name
                    on: backend.style === modelData.id
                    onClicked: { backend.style = modelData.id; backend.write() }
                }
            }
            ToggleChip {
                text: qsTr("Link")
                hint: qsTr("End drafts with a link to the repository")
                on: backend.includeLink
                onClicked: backend.includeLink = !backend.includeLink
            }
            ToggleChip {
                objectName: "mapChip"
                text: qsTr("Map picture")
                hint: qsTr("Copy the map when posting, ready to paste into X")
                on: backend.attachMap
                onClicked: backend.attachMap = !backend.attachMap
            }
        }

        // The picture follows the map at once; the text waits to be asked, as it may have been edited.
        Rectangle {
            id: outdated
            objectName: "outdated"
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            visible: backend.draftOutdated
            radius: theme.radius
            color: Qt.alpha(theme.colors.yellow, 0.12)
            border.color: Qt.alpha(theme.colors.yellow, 0.6)
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 8
                spacing: 8
                Label {
                    Layout.fillWidth: true
                    text: qsTr("This draft is about other days.")
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                ToggleChip { text: qsTr("Keep"); onClicked: backend.keepDraft() }
                ToggleChip { objectName: "redraft"; text: qsTr("Redraft"); on: true; onClicked: backend.write() }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            Item {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                Layout.alignment: Qt.AlignTop
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: theme.accent
                    visible: picture.status !== Image.Ready
                    Label {
                        anchors.centerIn: parent
                        text: backend.login.charAt(0).toUpperCase()
                        font.pixelSize: 20
                        color: theme.accentForeground
                    }
                }
                Image {
                    id: picture
                    anchors.fill: parent
                    source: backend.avatar
                    smooth: true
                    mipmap: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                        Layout.maximumWidth: 220
                        text: backend.name
                        textFormat: Text.PlainText
                        font.pixelSize: 15
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        text: backend.login ? "@" + backend.login : ""
                        font.pixelSize: 14
                        opacity: 0.6
                        elide: Text.ElideRight
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 70
                    contentWidth: availableWidth
                    TextArea {
                        id: field
                        objectName: "editor"
                        text: ""
                        wrapMode: TextArea.Wrap
                        textFormat: TextEdit.PlainText
                        font.pixelSize: 16
                        // Material sets each side by itself, so padding alone does nothing.
                        leftPadding: 0
                        rightPadding: 0
                        topPadding: 4
                        bottomPadding: 4
                        background: null
                        color: theme.foreground
                        selectionColor: theme.accent
                        selectedTextColor: theme.accentForeground
                        selectByMouse: true
                        onTextChanged: backend.draft = text
                        Keys.onEscapePressed: focus = false
                        Component.onCompleted: text = backend.draft

                        // Material's own placeholder floats up into a label.
                        Label {
                            visible: field.length === 0
                            topPadding: 4
                            text: qsTr("What did you ship?")
                            font.pixelSize: 16
                            opacity: 0.5
                        }
                    }
                }

                MapCard {
                    id: mapCard
                    objectName: "card"
                    // As wide as the post, unless that leaves no room to write. Measured from the
                    // panel, as the column around it can't get narrower than the picture.
                    readonly property real room: composer.height - 357 - options.height - (outdated.visible ? 56 : 0)
                    readonly property real fit: Math.max(0, Math.min(composer.width - 88, room * 16 / 9))
                    Layout.preferredWidth: fit
                    Layout.preferredHeight: fit * 9 / 16
                    visible: backend.attachMap && fit > 160
                    days: backend.days
                    login: backend.login
                    from: backend.from
                    to: backend.to
                    heat: theme.colors.green || theme.accent
                    background: theme.background
                    foreground: theme.foreground
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Qt.alpha(theme.foreground, 0.14)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            ActionButton {
                objectName: "writeButton"
                text: qsTr("Draft")
                hint: qsTr("Write a draft from what is ticked")
                onClicked: backend.write()
            }
            ActionButton {
                objectName: "claudeButton"
                text: backend.writing ? qsTr("Writing…") : qsTr("Ask Claude")
                hint: qsTr("Sends the ticked titles to Claude for a draft")
                enabled: !backend.writing
                onClicked: backend.writeWithClaude()
            }
            Item { Layout.fillWidth: true }

            // How much of the post is left, as X shows it.
            Label {
                objectName: "left"
                visible: composer.remaining <= 40
                text: composer.remaining.toLocaleString(Qt.locale(), 'f', 0)
                font.pixelSize: 12
                color: composer.remaining < 0 ? theme.colors.red : theme.foreground
            }
            Shape {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 3
                    strokeColor: Qt.alpha(theme.foreground, 0.18)
                    fillColor: "transparent"
                    PathAngleArc { centerX: 12; centerY: 12; radiusX: 10; radiusY: 10; startAngle: 0; sweepAngle: 360 }
                }
                ShapePath {
                    strokeWidth: 3
                    strokeColor: composer.remaining < 0 ? theme.colors.red : composer.remaining <= 20 ? theme.colors.yellow : theme.accent
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: 12; centerY: 12; radiusX: 10; radiusY: 10; startAngle: -90
                        sweepAngle: 360 * Math.min(1, backend.draftLength / backend.limit)
                    }
                }
            }
            ActionButton {
                text: qsTr("Copy")
                // C still copies where there is no room for the button.
                visible: composer.width >= 415
                enabled: backend.draft.trim() !== ""
                onClicked: { backend.copyDraft(); composer.copied() }
            }
            ActionButton {
                objectName: "postButton"
                text: qsTr("Post on X")
                primary: true
                enabled: backend.draft.trim() !== ""
                hint: qsTr("Opens the post in X, where you send it")
                onClicked: composer.post()
            }
        }
    }
}

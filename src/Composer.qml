import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Shapes
import Gitweet

// Where the post is written, made to feel like X's own composer.
Rectangle {
    id: composer
    property alias editor: field
    property alias card: mapCard
    property alias choosing: styles.visible
    readonly property int remaining: backend.limit - backend.draftLength
    readonly property bool empty: backend.draft.trim() === ""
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
        page.contentY = 0
    }
    function post() {
        if (composer.empty)
            return
        if (backend.attachMap)
            mapCard.copy()
        backend.post()
        composer.posted()
    }

    component StyleChoice: MenuItem {
        id: choice
        required property string style
        readonly property bool current: backend.style === style
        onTriggered: { backend.style = style; backend.write() }
        contentItem: RowLayout {
            Label {
                Layout.fillWidth: true
                text: choice.text
                font.pixelSize: 14
                font.bold: choice.current
            }
            Label { text: "✓"; color: theme.accent; font.bold: true; opacity: choice.current ? 1 : 0 }
        }
    }

    // Claude at work, along the top edge as X shows a post on its way.
    Rectangle {
        id: progress
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 3
        clip: true
        visible: backend.writing
        color: Qt.alpha(theme.accent, 0.2)
        Rectangle {
            width: parent.width * 0.3
            height: parent.height
            color: theme.accent
            NumberAnimation on x {
                running: progress.visible
                loops: Animation.Infinite
                from: -progress.width * 0.3
                to: progress.width
                duration: 1200
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        anchors.bottomMargin: 10
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 2
            // Where X asks who can see the post, this asks what kind it is.
            PillButton {
                id: stylePill
                objectName: "stylePill"
                readonly property var names: ({ shipped: qsTr("Shipped list"), short: qsTr("One thing"), numbers: qsTr("Numbers") })
                text: names[backend.style] + "  ⌄"
                hint: qsTr("Switch the style of the draft")
                outlined: true
                onClicked: styles.visible ? styles.close() : styles.open()
                Menu {
                    id: styles
                    objectName: "styles"
                    y: stylePill.height + 4
                    width: 190
                    background: Rectangle {
                        color: theme.background
                        border.color: Qt.alpha(theme.foreground, 0.22)
                        radius: theme.radius
                    }
                    StyleChoice { text: stylePill.names.shipped; style: "shipped" }
                    StyleChoice { text: stylePill.names.short; style: "short" }
                    StyleChoice { text: stylePill.names.numbers; style: "numbers" }
                }
            }
            Item { Layout.fillWidth: true }
            PillButton {
                objectName: "writeButton"
                text: qsTr("Draft")
                hint: qsTr("Write a draft from what is ticked")
                onClicked: backend.write()
            }
            PillButton {
                objectName: "claudeButton"
                text: backend.writing ? qsTr("Writing…") : qsTr("Ask Claude")
                hint: qsTr("Sends the ticked titles to Claude for a draft")
                enabled: !backend.writing
                onClicked: backend.writeWithClaude()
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
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    text: qsTr("This draft is about other days.")
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                PillButton { text: qsTr("Keep"); onClicked: backend.keepDraft() }
                PillButton { objectName: "redraft"; text: qsTr("Redraft"); outlined: true; onClicked: backend.write() }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            Item {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignTop
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: theme.accent
                    visible: picture.status !== Image.Ready
                    Label {
                        anchors.centerIn: parent
                        text: backend.login.charAt(0).toUpperCase()
                        font.pixelSize: 18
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

            // The text grows and the picture follows right under it, scrolling as one.
            Flickable {
                id: page
                objectName: "page"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, mapCard.visible ? mapCard.y + mapCard.height : field.height)
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { }

                function follow(top, bottom) {
                    if (top < contentY)
                        contentY = Math.max(0, top)
                    else if (bottom > contentY + height)
                        contentY = bottom - height
                }

                // Anywhere in the post starts writing.
                MouseArea {
                    width: page.width
                    height: page.contentHeight
                    cursorShape: Qt.IBeamCursor
                    onClicked: {
                        field.forceActiveFocus()
                        field.cursorPosition = field.length
                    }
                }

                TextArea {
                    id: field
                    objectName: "editor"
                    width: page.width
                    text: ""
                    wrapMode: TextArea.Wrap
                    textFormat: TextEdit.PlainText
                    font.pixelSize: 18
                    // Material sets each side by itself, so padding alone does nothing.
                    leftPadding: 0
                    rightPadding: 8
                    topPadding: 7
                    bottomPadding: 7
                    background: null
                    color: theme.foreground
                    selectionColor: theme.accent
                    selectedTextColor: theme.accentForeground
                    selectByMouse: true
                    // Setting up the colors counts as a change too, before the saved draft is in.
                    property bool ready: false
                    onTextChanged: if (ready) backend.draft = text
                    onCursorRectangleChanged: if (activeFocus) page.follow(cursorRectangle.y - 7, cursorRectangle.y + cursorRectangle.height + 7)
                    Keys.onEscapePressed: focus = false
                    Component.onCompleted: { text = backend.draft; ready = true }

                    PostHighlighter {
                        target: field.textDocument
                        link: theme.accent
                        excess: Qt.alpha(theme.colors.red, 0.4)
                    }

                    // Material's own placeholder floats up into a label.
                    Label {
                        visible: field.length === 0
                        topPadding: 7
                        text: qsTr("What did you ship?")
                        font.pixelSize: 18
                        opacity: 0.5
                    }
                }

                MapCard {
                    id: mapCard
                    objectName: "card"
                    // As wide as the post, or smaller to keep it in sight, until it would be too small to read.
                    readonly property real full: (page.width - 8) * 9 / 16
                    y: field.height + 8
                    height: Math.max(Math.min(full, 150), Math.min(full, page.height - y))
                    width: height * 16 / 9
                    corner: 16
                    visible: backend.attachMap
                    days: backend.days
                    login: backend.login
                    from: backend.from
                    to: backend.to
                    heat: theme.colors.green || theme.accent
                    background: theme.background
                    foreground: theme.foreground

                    Rectangle {
                        anchors.fill: parent
                        radius: mapCard.corner
                        color: "transparent"
                        border.color: Qt.alpha(theme.foreground, 0.18)
                    }
                    IconButton {
                        objectName: "removeCard"
                        // The picture reads left to right in every language, so this stays clear of its number.
                        x: parent.width - width - 8
                        y: 8
                        width: 28
                        height: 28
                        visible: mapCard.y + y >= page.contentY && mapCard.y + y + height <= page.contentY + page.height
                        text: qsTr("Remove")
                        path: "M5 5L19 19M19 5L5 19"
                        // On a picture of any color, as X does it.
                        tint: "white"
                        fill: Qt.rgba(0, 0, 0, hovered ? 0.6 : 0.75)
                        onClicked: backend.attachMap = false
                    }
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
            spacing: 2

            IconButton {
                objectName: "mapButton"
                Layout.leftMargin: -7
                text: qsTr("Map picture")
                hint: qsTr("Copy the map when posting, ready to paste into X")
                path: "M5 3.5H19A1.5 1.5 0 0 1 20.5 5V19A1.5 1.5 0 0 1 19 20.5H5A1.5 1.5 0 0 1 3.5 19V5A1.5 1.5 0 0 1 5 3.5ZM3.5 16L8.5 11L17.5 20M14 16.5L16.5 14L20.5 18M15.5 8.5H15.6"
                on: backend.attachMap
                onClicked: backend.attachMap = !backend.attachMap
            }
            IconButton {
                objectName: "linkButton"
                text: qsTr("Link")
                hint: qsTr("End drafts with a link to the repository")
                path: "M10 13A5 5 0 0 0 17.54 13.54L20.54 10.54A5 5 0 0 0 13.47 3.47L11.75 5.18M14 11A5 5 0 0 0 6.46 10.46L3.46 13.46A5 5 0 0 0 10.53 20.53L12.24 18.82"
                on: backend.includeLink
                onClicked: backend.includeLink = !backend.includeLink
            }
            IconButton {
                objectName: "copyButton"
                text: qsTr("Copy the text")
                path: "M10 9H19A1 1 0 0 1 20 10V19A1 1 0 0 1 19 20H10A1 1 0 0 1 9 19V10A1 1 0 0 1 10 9ZM5 15H4A1 1 0 0 1 3 14V4A1 1 0 0 1 4 3H14A1 1 0 0 1 15 4V5"
                enabled: !composer.empty
                onClicked: { backend.copyDraft(); composer.copied() }
            }
            Item { Layout.fillWidth: true }

            // How much of the post is left, as X shows it: a ring that grows a
            // number near the end, and only the number once well past it.
            Item {
                id: ring
                objectName: "ring"
                readonly property bool near: composer.remaining <= 20
                readonly property color tint: composer.remaining < 0 ? theme.colors.red : near ? theme.colors.yellow : theme.accent
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                visible: !composer.empty
                Shape {
                    anchors.centerIn: parent
                    width: 30
                    height: 30
                    scale: ring.near ? 1 : 0.7
                    visible: composer.remaining > -10
                    preferredRendererType: Shape.CurveRenderer
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    ShapePath {
                        strokeWidth: 2.5
                        strokeColor: Qt.alpha(theme.foreground, 0.18)
                        fillColor: "transparent"
                        PathAngleArc { centerX: 15; centerY: 15; radiusX: 13; radiusY: 13; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {
                        strokeWidth: 2.5
                        strokeColor: ring.tint
                        fillColor: "transparent"
                        PathAngleArc {
                            centerX: 15; centerY: 15; radiusX: 13; radiusY: 13; startAngle: -90
                            sweepAngle: 360 * Math.min(1, backend.draftLength / backend.limit)
                        }
                    }
                }
                Label {
                    objectName: "left"
                    anchors.centerIn: parent
                    visible: ring.near
                    text: composer.remaining.toLocaleString(Qt.locale(), 'f', 0)
                    font.pixelSize: 12
                    color: composer.remaining < 0 ? theme.colors.red : theme.foreground
                }
            }
            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 28
                Layout.leftMargin: 8
                Layout.rightMargin: 10
                visible: ring.visible
                color: Qt.alpha(theme.foreground, 0.2)
            }
            PillButton {
                objectName: "postButton"
                text: qsTr("Post on X")
                filled: true
                enabled: !composer.empty
                hint: qsTr("Opens the post in X, where you send it")
                onClicked: composer.post()
            }
        }
    }
}

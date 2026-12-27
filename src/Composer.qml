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
    readonly property bool choosing: styles.visible || review.visible || preview.visible
    readonly property bool attached: backend.attachMap && backend.calendarReady
    readonly property bool canAsk: backend.activity.selectedCount > 0 && !backend.writing && !backend.loading && !backend.activityLoading
    readonly property bool narrow: width < Math.max(420 + (theme.textSize - 12) * 24,
        stylePill.implicitWidth + draftAction.implicitWidth + claudeAction.implicitWidth + codexAction.implicitWidth + 58)
    readonly property bool thumbnail: height < 460 || height - field.height < (narrow ? 345 : 305) + (outdated.visible ? 56 : 0)
    readonly property int remaining: backend.limit - backend.draftLength
    readonly property bool empty: backend.draft.trim() === ""
    signal posted(bool withPicture)
    signal copied()

    color: theme.colors.lighter_background || Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.05))
    border.color: Qt.alpha(theme.foreground, 0.14)
    radius: theme.radius

    // Goes in through the document, so undo brings back what was there.
    function replace(text) {
        highlighter.replaceText(text)
        field.cursorPosition = 0
        page.contentY = 0
    }
    function switchAccount() {
        field.text = backend.draft
        highlighter.clearUndoHistory()
        page.contentY = 0
        preview.close()
        review.close()
    }
    function post() {
        if (!backend.canOpen || composer.choosing)
            return
        if (attached && !mapCard.copy())
            return
        if (backend.post())
            composer.posted(attached)
    }
    function ask(provider) {
        if (!canAsk)
            return
        if (backend.activity.selectedPrivateCount > 0) {
            review.lateReply = false
            review.provider = provider
            review.titles = backend.assistantTitles()
            review.open()
        } else {
            requestDraft(provider)
        }
    }
    function requestDraft(provider) {
        if (provider === "Codex")
            backend.writeWithCodex()
        else
            backend.writeWithClaude()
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
                font.pixelSize: theme.textSize + 2
                font.bold: choice.current
            }
            Label { text: "✓"; color: theme.accent; font.bold: true; opacity: choice.current ? 1 : 0 }
        }
    }

    // An assistant at work, along the top edge as X shows a post on its way.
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
        anchors.margins: composer.narrow ? 12 : 16
        anchors.bottomMargin: 10
        spacing: composer.narrow ? 8 : 12

        GridLayout {
            Layout.fillWidth: true
            columns: composer.narrow ? 1 : 2
            columnSpacing: 4
            rowSpacing: 4
            RowLayout {
                Layout.fillWidth: true
                spacing: 2
                // Where X asks who can see the post, this asks what kind it is.
                PillButton {
                    id: stylePill
                    Layout.alignment: Qt.AlignLeft
                    Layout.fillWidth: false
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
                        width: Math.max(190, 15 * theme.textSize)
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
                    id: draftAction
                    objectName: "writeButton"
                    text: qsTr("Draft")
                    enabled: backend.activity.selectedCount > 0 && !backend.activityLoading && !backend.loading
                    hint: qsTr("Write a draft from what is ticked")
                    onClicked: backend.write()
                }
            }
            RowLayout {
                Layout.fillWidth: composer.narrow
                spacing: composer.narrow ? 8 : 2
                PillButton {
                    id: claudeAction
                    objectName: "claudeButton"
                    Layout.fillWidth: composer.narrow
                    Layout.preferredWidth: composer.narrow ? 1 : implicitWidth
                    outlined: composer.narrow
                    text: backend.writingProvider === "claude" ? qsTr("Writing…") : qsTr("Ask Claude")
                    hint: qsTr("Sends the ticked titles to Claude for a draft")
                    enabled: composer.canAsk
                    onClicked: composer.ask("Claude")
                }
                PillButton {
                    id: codexAction
                    objectName: "codexButton"
                    Layout.fillWidth: composer.narrow
                    Layout.preferredWidth: composer.narrow ? 1 : implicitWidth
                    outlined: composer.narrow
                    text: backend.writingProvider === "codex" ? qsTr("Writing…") : qsTr("Ask Codex")
                    hint: qsTr("Sends the ticked titles to Codex for a draft")
                    enabled: composer.canAsk
                    onClicked: composer.ask("Codex")
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: backend.alternative !== ""
            PillButton {
                objectName: "reviewReply"
                text: qsTr("Review reply")
                outlined: true
                onClicked: {
                    review.lateReply = true
                    review.titles = [backend.alternative]
                    review.open()
                }
            }
            Item { Layout.fillWidth: true }
            PillButton { text: qsTr("Dismiss"); onClicked: backend.dismissAlternative() }
        }

        // The picture follows the map at once; the text waits to be asked, as it may have been edited.
        Rectangle {
            id: outdated
            objectName: "outdated"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(44, theme.textSize * 3 + 8)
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
                    text: {
                        if (!translator.language || !backend.draftOutdated)
                            return ""
                        const first = backend.draftFrom.toLocaleDateString(Qt.locale(), Locale.ShortFormat)
                        const last = backend.draftTo.toLocaleDateString(Qt.locale(), Locale.ShortFormat)
                        return qsTr("Draft for %1").arg(first === last ? first : first + " – " + last)
                    }
                    font.pixelSize: theme.textSize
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
                visible: composer.width >= 390 && backend.login !== ""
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

            // On smaller windows the attachment stays accessible outside the scrolling editor.
            Flickable {
                id: page
                objectName: "page"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, composer.attached && !composer.thumbnail ? mapCard.y + mapCard.height : field.height)
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {
                    id: editorScrollBar
                    policy: page.contentHeight > page.height + 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                    width: 6
                    padding: 0
                    contentItem: Rectangle {
                        radius: 3
                        color: Qt.alpha(theme.foreground, editorScrollBar.hovered || editorScrollBar.pressed ? 0.6 : 0.28)
                    }
                }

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
                    font.pixelSize: theme.textSize + (composer.narrow ? 4 : 6)
                    Accessible.name: qsTr("Post text")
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
                        id: highlighter
                        target: field.textDocument
                        link: theme.accent
                        excess: Qt.alpha(theme.colors.red, 0.4)
                    }

                    // Material's own placeholder floats up into a label.
                    Label {
                        visible: field.length === 0
                        topPadding: 7
                        text: qsTr("What did you ship?")
                        width: field.width
                        elide: Text.ElideRight
                        font.pixelSize: field.font.pixelSize
                        opacity: 0.88
                    }
                }

                MapCard {
                    id: mapCard
                    objectName: "card"
                    parent: composer.thumbnail ? thumbnailHolder : page.contentItem
                    readonly property real full: Math.max(1, page.width - 8) * 9 / 16
                    y: composer.thumbnail ? 0 : field.height + 8
                    height: composer.thumbnail ? 36 : Math.max(1, Math.min(full, page.height - y))
                    width: height * 16 / 9
                    corner: composer.thumbnail ? 4 : 16
                    visible: composer.attached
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
                        visible: !composer.thumbnail && mapCard.y + y >= page.contentY && mapCard.y + y + height <= page.contentY + page.height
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

        RowLayout {
            Layout.fillWidth: true
            visible: composer.attached && composer.thumbnail
            spacing: 8
            Item {
                id: thumbnailHolder
                Layout.preferredWidth: 64
                Layout.preferredHeight: 36
                TapHandler { onTapped: preview.open() }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
            PillButton {
                objectName: "previewMap"
                text: qsTr("Preview map")
                onClicked: preview.open()
            }
            Item { Layout.fillWidth: true }
            IconButton {
                objectName: "removeThumbnail"
                text: qsTr("Remove")
                path: "M5 5L19 19M19 5L5 19"
                onClicked: backend.attachMap = false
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
                on: composer.attached
                enabled: backend.calendarReady
                onClicked: backend.attachMap = !backend.attachMap
            }
            IconButton {
                objectName: "linkButton"
                text: qsTr("Link")
                hint: qsTr("Include a repository link in the next draft")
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

            Label {
                visible: composer.attached && !composer.empty && composer.width >= 510
                text: qsTr("Paste map in X with Ctrl+V")
                font.pixelSize: theme.textSize
                opacity: 0.9
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                Layout.rightMargin: 8
                elide: Text.ElideRight
            }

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
                    text: translator.language && composer.remaining.toLocaleString(Qt.locale(), 'f', 0)
                    font.pixelSize: theme.textSize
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
                text: qsTr("Open in X")
                filled: true
                enabled: backend.canOpen
                hint: composer.attached ? qsTr("Paste map in X with Ctrl+V") : qsTr("Opens the post in X, where you send it")
                onClicked: composer.post()
            }
        }
    }

    Popup {
        id: preview
        objectName: "mapPreview"
        anchors.centerIn: Overlay.overlay
        width: Math.min(800, (Overlay.overlay ? Overlay.overlay.width : 720) - 64, ((Overlay.overlay ? Overlay.overlay.height : 600) - 100) * 16 / 9)
        height: width * 9 / 16
        padding: 0
        modal: true
        focus: true
        Overlay.modal: Rectangle { color: "#99000000" }
        background: Rectangle { color: theme.background; border.color: theme.foreground }
        contentItem: MapCard {
            days: mapCard.days
            login: mapCard.login
            from: mapCard.from
            to: mapCard.to
            heat: mapCard.heat
            background: mapCard.background
            foreground: mapCard.foreground
            IconButton {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 12
                text: qsTr("Close")
                path: "M5 5L19 19M19 5L5 19"
                onClicked: preview.close()
            }
        }
    }

    Popup {
        id: review
        objectName: "confirmPrivate"
        property bool lateReply: false
        property string provider
        property var titles: []
        onClosed: { titles = []; titleList.positionViewAtBeginning() }
        anchors.centerIn: Overlay.overlay
        width: Math.min(520, (Overlay.overlay ? Overlay.overlay.width : 720) - 48)
        // Size from the request, independent of the list's changing viewport.
        height: Math.min((Overlay.overlay ? Overlay.overlay.height : 600) - 48, 480,
                         110 + 5 * theme.textSize + (lateReply ? 4 : Math.max(2, titles.length)) * (theme.textSize + 12))
        padding: 20
        modal: true
        focus: true
        Overlay.modal: Rectangle { color: "#99000000" }
        background: Rectangle { color: theme.background; border.color: theme.colors.selection; radius: theme.radius }
        Connections {
            target: backend
            function onAlternativeChanged() {
                if (review.lateReply && !backend.alternative)
                    review.close()
            }
        }
        Connections {
            target: backend.activity
            // The backend dismisses a late reply when its actual inputs change.
            function onChanged() { if (review.visible && !review.lateReply) review.close() }
        }
        contentItem: ColumnLayout {
            spacing: 12
            LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
            LayoutMirroring.childrenInherit: true
            Label {
                text: review.lateReply ? qsTr("Review reply") : qsTr("Send private work to %1?").arg(review.provider)
                font.pixelSize: theme.textSize + 5
                font.bold: true
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            Label {
                text: review.lateReply ? qsTr("You edited the draft while waiting. Use this reply to replace it?")
                    : qsTr("Your selection includes private work. Only the titles below will be sent.")
                font.pixelSize: theme.textSize + 1
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            ListView {
                id: titleList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: review.titles
                spacing: 10
                ScrollBar.vertical: ScrollBar {}
                delegate: Label {
                    required property string modelData
                    text: modelData
                    textFormat: Text.PlainText
                    width: ListView.view.width - 16
                    wrapMode: Text.Wrap
                    font.pixelSize: theme.textSize + 1
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                PillButton { text: qsTr("Cancel"); onClicked: review.close() }
                PillButton {
                    objectName: "confirmSend"
                    text: review.lateReply ? qsTr("Use reply") : qsTr("Send titles")
                    filled: true
                    enabled: review.lateReply ? backend.alternative !== "" : composer.canAsk
                    onClicked: {
                        review.close()
                        if (review.lateReply)
                            backend.useAlternative()
                        else
                            composer.requestDraft(review.provider)
                    }
                }
            }
        }
    }
}

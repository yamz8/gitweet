import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1180
    height: 820
    minimumWidth: Math.max(720, theme.textSize * 50)
    minimumHeight: Math.max(600, theme.textSize * 40)
    visible: true
    title: "Gitweet"
    color: theme.background

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    // Single keys are off while the post is being typed or a popup is open.
    readonly property bool browsing: !composer.editor.activeFocus && !composer.choosing && !help.visible && !history.visible && !unsaved.visible

    function say(text) {
        toast.text = text
        toastTimer.restart()
    }
    function nextStyle() {
        const styles = ["shipped", "short", "numbers"]
        backend.style = styles[(styles.indexOf(backend.style) + 1) % styles.length]
        backend.write()
    }

    property bool discard: false
    onClosing: close => {
        if (!discard && !backend.flush()) {
            close.accepted = false
            unsaved.open()
        }
    }
    onActiveChanged: if (active) backend.refreshIfStale()
    Component.onCompleted: backend.refreshIfStale()

    Connections {
        target: backend
        function onSuggested(text) { composer.replace(text) }
        function onAccountChanged() { composer.switchAccount(); history.close() }
    }

    Shortcut { sequence: "?"; enabled: !composer.editor.activeFocus && !history.visible && !composer.choosing && !unsaved.visible; onActivated: help.opened ? help.close() : help.open() }
    Shortcut { sequence: "Q"; enabled: win.browsing; onActivated: win.close() }
    Shortcut { sequences: ["Ctrl+Q", "Ctrl+W"]; onActivated: win.close() }
    Shortcut { sequence: "Space"; enabled: win.browsing && !activityPane.navigating; onActivated: backend.write() }
    Shortcut { sequence: "A"; autoRepeat: false; enabled: win.browsing && composer.canAsk; onActivated: composer.ask("Claude") }
    Shortcut { sequence: "D"; autoRepeat: false; enabled: win.browsing && composer.canAsk; onActivated: composer.ask("Codex") }
    Shortcut { sequence: "F"; enabled: win.browsing && backend.activity.count > 0; onActivated: activityPane.focusList() }
    Shortcut { sequence: "S"; enabled: win.browsing; onActivated: win.nextStyle() }
    Shortcut { sequence: "E"; enabled: win.browsing; onActivated: composer.editor.forceActiveFocus() }
    Shortcut {
        sequences: ["Ctrl+Return", "Ctrl+Enter"]
        enabled: backend.canOpen && !help.visible && !history.visible && !composer.choosing && !unsaved.visible
        autoRepeat: false
        onActivated: composer.post()
    }
    Shortcut { sequence: "C"; enabled: win.browsing && backend.draft.trim() !== ""; onActivated: { backend.copyDraft(); win.say(qsTr("Text copied")) } }
    Shortcut { sequence: "I"; enabled: win.browsing && backend.calendarReady; onActivated: { if (composer.card.copy()) win.say(qsTr("Map picture copied")) } }
    Shortcut {
        sequence: "Shift+I"
        enabled: win.browsing && backend.calendarReady
        onActivated: {
            const path = composer.card.save()
            win.say(path ? qsTr("Saved %1").arg(path) : qsTr("The picture could not be saved"))
        }
    }
    Shortcut { sequences: [StandardKey.Undo]; enabled: win.browsing; onActivated: composer.editor.undo() }
    Shortcut { sequences: [StandardKey.Redo]; enabled: win.browsing; onActivated: composer.editor.redo() }
    Shortcut { sequence: "1"; enabled: win.browsing; onActivated: backend.selectLast(1) }
    Shortcut { sequence: "2"; enabled: win.browsing; onActivated: backend.selectLast(7) }
    Shortcut { sequence: "3"; enabled: win.browsing; onActivated: backend.selectLast(30) }
    Shortcut { sequence: "Left"; enabled: win.browsing; onActivated: map.move(-7, false) }
    Shortcut { sequence: "Right"; enabled: win.browsing; onActivated: map.move(7, false) }
    Shortcut { sequence: "Up"; enabled: win.browsing && !activityPane.navigating; onActivated: map.move(-1, false) }
    Shortcut { sequence: "Down"; enabled: win.browsing && !activityPane.navigating; onActivated: map.move(1, false) }
    Shortcut { sequence: "Shift+Left"; enabled: win.browsing; onActivated: map.move(-7, true) }
    Shortcut { sequence: "Shift+Right"; enabled: win.browsing; onActivated: map.move(7, true) }
    Shortcut { sequence: "Shift+Up"; enabled: win.browsing; onActivated: map.move(-1, true) }
    Shortcut { sequence: "Shift+Down"; enabled: win.browsing; onActivated: map.move(1, true) }
    Shortcut { sequence: "P"; enabled: win.browsing; onActivated: backend.showPrivate = !backend.showPrivate }
    Shortcut { sequence: "L"; enabled: win.browsing; onActivated: backend.includeLink = !backend.includeLink }
    Shortcut { sequence: "M"; enabled: win.browsing && backend.calendarReady; onActivated: backend.attachMap = !backend.attachMap }
    Shortcut { sequence: "H"; enabled: win.browsing; onActivated: history.open() }
    Shortcut { sequence: "R"; enabled: win.browsing; onActivated: backend.refresh() }

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        // A click outside the post puts the single-key shortcuts back.
        MouseArea {
            anchors.fill: parent
            onPressed: composer.editor.focus = false
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: win.width < 850 ? 14 : 20
            spacing: win.height < 710 ? 10 : 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    id: total
                    objectName: "total"
                    Layout.fillWidth: true
                    readonly property string year: qsTr("%Ln contributions in the last year", "", backend.total)
                    // The streak shows only where all of it fits.
                    text: !backend.calendarReady ? qsTr("GitHub activity")
                        : backend.stale ? qsTr("Cached map")
                        : backend.streak > 1 && both.advanceWidth < width ? both.text
                        : annual.advanceWidth < width ? year : qsTr("%Ln contributions", "", backend.total)
                    TextMetrics { id: annual; font: total.font; text: total.year }
                    TextMetrics {
                        id: both
                        font: total.font
                        text: total.year + "  ·  " + qsTr("%Ln days in a row", "", backend.streak)
                    }
                    font.pixelSize: theme.textSize + 4
                    font.bold: true
                    elide: Text.ElideRight
                }
                ToggleChip {
                    text: qsTr("Today")
                    visible: backend.calendarReady
                    on: backend.days.length > 0 && backend.to === backend.days.length - 1 && backend.from === backend.to
                    onClicked: backend.selectLast(1)
                }
                ToggleChip {
                    text: qsTr("7 days")
                    visible: backend.calendarReady
                    on: backend.to === backend.days.length - 1 && backend.to - backend.from === 6
                    onClicked: backend.selectLast(7)
                }
                ToggleChip {
                    text: qsTr("30 days")
                    visible: backend.calendarReady
                    on: backend.to === backend.days.length - 1 && backend.to - backend.from === 29
                    onClicked: backend.selectLast(30)
                }
                ToggleChip { text: qsTr("Earlier posts"); onClicked: history.open() }
                ToggleChip {
                    enabled: !backend.loading
                    text: backend.loading ? qsTr("Refreshing…") : qsTr("Refresh")
                    onClicked: backend.refresh()
                }
                ToggleChip { text: "?"; hint: qsTr("Show or hide the shortcuts"); onClicked: help.open() }
            }

            ContributionMap {
                id: map
                objectName: "map"
                visible: backend.calendarReady
                Layout.fillWidth: true
                Layout.preferredHeight: implicitHeight
                z: 1
            }

            Rectangle {
                objectName: "problem"
                Layout.fillWidth: true
                Layout.preferredHeight: problemRow.implicitHeight + 18
                visible: backend.error !== ""
                radius: theme.radius
                color: Qt.alpha(theme.colors.red, 0.15)
                border.color: theme.colors.red
                RowLayout {
                    id: problemRow
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 10
                    Label {
                        id: problem
                        Layout.fillWidth: true
                        text: backend.error
                        textFormat: Text.PlainText
                        font.pixelSize: theme.textSize + 1
                        wrapMode: Text.Wrap
                    }
                    ToggleChip {
                        visible: backend.signedOut
                        text: qsTr("Copy command")
                        onClicked: { backend.copyLoginCommand(); win.say(qsTr("Command copied")) }
                    }
                    ToggleChip {
                        visible: !backend.calendarReady || backend.stale || backend.partialResults
                        enabled: !backend.loading
                        text: qsTr("Retry")
                        onClicked: backend.refresh()
                    }
                    ToggleChip {
                        visible: backend.calendarReady
                        text: qsTr("Dismiss")
                        onClicked: backend.dismissError()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: win.width < 850 ? 14 : 20
                ActivityList {
                    id: activityPane
                    visible: backend.calendarReady || backend.loading
                    // Equal preferred widths share the window evenly.
                    Layout.preferredWidth: 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
                Composer {
                    id: composer
                    objectName: "composer"
                    Layout.preferredWidth: 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    onPosted: withPicture => win.say(withPicture ? qsTr("Map picture copied. Press Ctrl+V in X to attach it.") : qsTr("Opened in X"))
                    onCopied: win.say(qsTr("Text copied"))
                }
            }
        }

        Rectangle {
            id: toast
            objectName: "toast"
            property alias text: toastLabel.text
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            width: Math.min(parent.width - 48, toastLabel.implicitWidth + 32)
            height: toastLabel.implicitHeight + 20
            radius: theme.radius
            color: theme.foreground
            opacity: toastTimer.running ? 1 : 0
            visible: opacity > 0
            z: 2
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Label {
                id: toastLabel
                anchors.centerIn: parent
                width: Math.min(implicitWidth, win.width - 80)
                color: theme.background
                font.pixelSize: theme.textSize + 1
                elide: Text.ElideMiddle
            }
            Timer { id: toastTimer; interval: 4000 }
        }
    }

    HelpPopup { id: help; objectName: "help" }
    HistoryPopup {
        id: history
        objectName: "historyPopup"
        onReuse: entry => { backend.reuse(entry); history.close() }
    }

    Popup {
        id: unsaved
        objectName: "unsaved"
        modal: true
        focus: true
        width: Math.min(540, win.width - 40)
        anchors.centerIn: Overlay.overlay
        padding: 20
        Overlay.modal: Rectangle { color: "#99000000" }
        background: Rectangle { color: theme.background; border.color: theme.colors.red; radius: theme.radius }
        contentItem: ColumnLayout {
            spacing: 14
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            Label { text: qsTr("Close without saving?"); font.bold: true; font.pixelSize: theme.textSize + 4 }
            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: backend.error }
            RowLayout {
                ToggleChip { text: qsTr("Copy draft"); onClicked: backend.copyDraft() }
                Item { Layout.fillWidth: true }
                ToggleChip { text: qsTr("Go back"); onClicked: unsaved.close() }
                ToggleChip { text: qsTr("Discard"); onClicked: { win.discard = true; win.close() } }
            }
        }
    }
}

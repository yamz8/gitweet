import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The calendar counts contributions. The checklist counts the work that can
// go in a draft, which can be a smaller set even when private work is shown.
ColumnLayout {
    id: pane
    spacing: 8
    readonly property bool navigating: list.activeFocus

    function focusList() {
        if (!list.count)
            return
        if (list.currentIndex < 0)
            list.currentIndex = 0
        list.forceActiveFocus(Qt.ShortcutFocusReason)
        list.positionViewAtIndex(list.currentIndex, ListView.Contain)
    }
    function kindName(kind) {
        return { release: qsTr("Release"), repo: qsTr("New repo"), merged: qsTr("Merged"), pr: qsTr("Pull request"),
                 issue: qsTr("Issue"), commit: qsTr("Commit") }[kind] || kind
    }
    function kindColor(kind) {
        return { release: theme.colors.yellow, repo: theme.colors.cyan, merged: theme.colors.magenta,
                 pr: theme.colors.green, issue: theme.colors.orange }[kind] || theme.foreground
    }
    function selectedDates() {
        if (!translator.language || !backend.calendarReady)
            return ""
        const first = backend.days[backend.from].date, last = backend.days[backend.to].date
        const locale = Qt.locale(), format = locale.dateFormat(Locale.ShortFormat)
        const monthFirst = format.indexOf("M") < format.indexOf("d")
        const full = monthFirst ? "MMM d, yyyy" : "d MMM yyyy"
        if (backend.from === backend.to)
            return first.toLocaleDateString(locale, full)
        if (first.getFullYear() !== last.getFullYear())
            return first.toLocaleDateString(locale, Locale.ShortFormat) + " – " + last.toLocaleDateString(locale, Locale.ShortFormat)
        return first.toLocaleDateString(locale, monthFirst ? "MMM d" : "d MMM") + " – " + last.toLocaleDateString(locale, full)
    }

    RowLayout {
        Layout.fillWidth: true
        visible: backend.calendarReady
        spacing: 10
        Label {
            objectName: "selectedDates"
            Layout.fillWidth: true
            text: pane.selectedDates()
            font.pixelSize: theme.textSize + 2
            font.bold: true
            wrapMode: Text.Wrap
        }
        Label {
            objectName: "contributionCount"
            text: qsTr("%Ln contributions", "", backend.selectionTotal)
            font.pixelSize: theme.textSize + 1
            opacity: 0.9
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        visible: backend.calendarReady
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                id: tally
                objectName: "ticked"
                Layout.fillWidth: true
                readonly property string chosen: translator.language && backend.activity.selectedCount.toLocaleString(Qt.locale(), 'f', 0)
                readonly property string total: translator.language && backend.activity.count.toLocaleString(Qt.locale(), 'f', 0)
                readonly property string summary: qsTr("%1 of %2 ticked").arg(chosen).arg(total)
                TextMetrics { id: measured; text: tally.summary; font: tally.font }
                text: width >= measured.advanceWidth ? summary : chosen + "/" + total
                Accessible.name: summary
                font.pixelSize: theme.textSize + 1
            }
            Label {
                visible: backend.activity.selectedPrivateCount > 0
                Layout.fillWidth: true
                text: qsTr("%Ln private", "", backend.activity.selectedPrivateCount)
                font.pixelSize: theme.textSize
                font.bold: true
                wrapMode: Text.Wrap
            }
        }
        ToggleChip {
            objectName: "selectAll"
            text: backend.activity.selectedCount ? qsTr("Untick all")
                : backend.showPrivate ? qsTr("Tick public") : qsTr("Tick all")
            visible: backend.activity.publicCount > 0 || backend.activity.selectedCount > 0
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
            activeFocusOnTab: count > 0
            keyNavigationEnabled: true
            highlightMoveDuration: 0
            readonly property var currentRow: currentItem
            onCountChanged: if (!count && activeFocus) pane.forceActiveFocus()
            Keys.onEscapePressed: pane.forceActiveFocus()
            Keys.onSpacePressed: event => {
                if (!currentRow || event.isAutoRepeat)
                    return
                if (event.modifiers & Qt.ShiftModifier)
                    backend.activity.toggleRepo(currentRow.repo)
                else
                    backend.activity.toggle(currentIndex)
            }

            section.property: "repo"
            section.delegate: Rectangle {
                id: group
                required property string section
                readonly property var counts: backend.activity.repoCounts[section]
                width: ListView.view.width
                height: theme.textSize + 24
                radius: Math.min(4, theme.radius)
                color: groupMouse.containsMouse ? Qt.alpha(theme.foreground, 0.08) : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: section
                Accessible.description: qsTr("Toggle this repository")
                Accessible.onPressAction: backend.activity.toggleRepo(section)
                ToolTip.visible: groupMouse.containsMouse
                ToolTip.delay: 500
                ToolTip.text: sectionTitle.truncated ? section : Accessible.description

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    anchors.rightMargin: 14
                    spacing: 8
                    Label {
                        id: sectionTitle
                        Layout.fillWidth: true
                        text: group.section
                        textFormat: Text.PlainText
                        font.pixelSize: theme.textSize + 1
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Label {
                        text: group.counts && translator.language
                            ? group.counts.selected.toLocaleString(Qt.locale(), 'f', 0) + "/" + group.counts.total.toLocaleString(Qt.locale(), 'f', 0)
                            : ""
                        font.pixelSize: theme.textSize
                        opacity: 0.85
                    }
                }
                MouseArea {
                    id: groupMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        pane.forceActiveFocus(Qt.MouseFocusReason)
                        backend.activity.toggleRepo(group.section)
                    }
                }
            }

            delegate: Rectangle {
                id: row
                required property int index
                required property string kind
                required property string repo
                required property string title
                required property bool isPrivate
                required property bool selected
                readonly property bool focused: ListView.isCurrentItem && list.activeFocus
                width: ListView.view.width
                height: Math.max(theme.textSize + 20, titleLabel.implicitHeight + 12)
                radius: Math.min(4, theme.radius)
                color: focused ? Qt.alpha(theme.accent, 0.12)
                    : mouse.containsMouse ? Qt.alpha(theme.foreground, 0.07) : "transparent"
                border.color: focused ? theme.accent : "transparent"
                Accessible.role: Accessible.CheckBox
                Accessible.name: repo + " · " + title
                Accessible.description: (isPrivate ? qsTr("Private") + " · " : "") + pane.kindName(kind)
                Accessible.checkable: true
                Accessible.checked: selected
                Accessible.focusable: true
                Accessible.focused: focused
                Accessible.onPressAction: backend.activity.toggle(index)

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        pane.forceActiveFocus(Qt.MouseFocusReason)
                        list.currentIndex = row.index
                        backend.activity.toggle(row.index)
                    }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    anchors.rightMargin: 14
                    spacing: 9
                    Rectangle {
                        Layout.preferredWidth: theme.textSize + 4
                        Layout.preferredHeight: theme.textSize + 4
                        radius: Math.min(4, theme.radius)
                        color: row.selected ? theme.accent : "transparent"
                        border.color: row.selected ? theme.accent : Qt.alpha(theme.foreground, 0.65)
                        Label {
                            anchors.centerIn: parent
                            visible: row.selected
                            text: "✓"
                            font.pixelSize: theme.textSize
                            font.bold: true
                            color: theme.accentForeground
                        }
                    }
                    Label {
                        id: titleLabel
                        Layout.fillWidth: true
                        text: row.title
                        textFormat: Text.PlainText
                        font.pixelSize: theme.textSize + 1
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        opacity: row.selected ? 1 : 0.85
                    }
                    Label {
                        visible: row.isPrivate
                        text: qsTr("Private")
                        font.bold: true
                        font.pixelSize: theme.textSize
                    }
                    RowLayout {
                        visible: row.kind !== "commit"
                        spacing: 5
                        Rectangle {
                            Layout.preferredWidth: 6
                            Layout.preferredHeight: 6
                            radius: width / 2
                            color: pane.kindColor(row.kind)
                        }
                        Label {
                            text: pane.kindName(row.kind)
                            font.pixelSize: theme.textSize
                        }
                    }
                }
                ToolTip {
                    visible: titleLabel.truncated && (mouse.containsMouse || row.focused)
                    delay: 400
                    width: Math.min(480, pane.width - 12)
                    contentItem: Label {
                        text: row.title
                        textFormat: Text.PlainText
                        font.pixelSize: theme.textSize + 1
                        wrapMode: Text.Wrap
                        color: theme.background
                    }
                    background: Rectangle { color: theme.foreground; radius: theme.radius }
                }
            }
        }

        Label {
            anchors.centerIn: parent
            width: parent.width - 48
            visible: backend.activity.count === 0 && (backend.calendarReady || backend.loading)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: theme.textSize + 1
            opacity: 0.9
            text: backend.activityLoading || backend.loading ? qsTr("Reading GitHub…")
                : backend.showPrivate ? qsTr("Nothing here. Pick other days on the map.")
                : qsTr("Nothing public here. Pick other days, or show private repos.")
        }
    }

    Label {
        Layout.fillWidth: true
        readonly property bool moreCommits: backend.commitTotal > backend.commitsShown && backend.commitsShown > 0
        visible: moreCommits || backend.partialResults
        text: moreCommits ? qsTr("The newest %1 of %2 commits. Pick fewer days to see the rest.")
            .arg(backend.commitsShown.toLocaleString(Qt.locale(), 'f', 0))
            .arg(backend.commitTotal.toLocaleString(Qt.locale(), 'f', 0))
            : qsTr("GitHub returned only some of the activity for these days.")
        font.pixelSize: theme.textSize
        wrapMode: Text.Wrap
        opacity: 0.9
    }
}

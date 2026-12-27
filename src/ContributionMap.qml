import QtQuick
import QtQuick.Controls

// The year, a square a day. Click a day, or drag across several, to write
// about them. Time runs left to right in every language, as on GitHub, so the
// map places its squares by x and is never mirrored.
Item {
    id: map
    property int hovered: -1
    // Where a drag or a run of Shift and arrow keys started.
    property int anchor: -1
    readonly property int weeks: backend.days.length ? backend.days[backend.days.length - 1].week + 1 : 53
    readonly property real pitch: Math.min(20, Math.floor((width - 40) / weeks))
    readonly property real cell: pitch - Math.max(2, Math.round(pitch * 0.18))
    readonly property real startX: Math.floor((width - 40 - weeks * pitch) / 2) + 40
    readonly property color heat: theme.colors.green || theme.accent
    readonly property int labelSize: Math.max(11, Math.min(theme.textSize - 1, pitch, 15))

    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true
    implicitHeight: pitch * 7 + 24

    // Presets, refreshes and history can change the selection from outside the map.
    Connections {
        target: backend
        function onSelectionChanged() { map.anchor = backend.to }
    }
    function select(start, end) {
        backend.select(start, end)
        // Keep the gesture's origin even when a drag crosses it in either direction.
        anchor = start
    }

    function shade(level) {
        const amount = [0, 0.35, 0.55, 0.78, 1][level]
        const paper = theme.background, ink = level ? heat : theme.foreground
        const share = level ? amount : 0.09
        return Qt.rgba(paper.r + (ink.r - paper.r) * share, paper.g + (ink.g - paper.g) * share,
                       paper.b + (ink.b - paper.b) * share, 1)
    }
    function indexAt(x, y) {
        const week = Math.floor((x - startX) / pitch), weekday = Math.floor((y - 22) / pitch)
        if (!backend.days.length || week < 0 || week >= weeks || weekday < 0 || weekday > 6)
            return -1
        const index = week * 7 + weekday - backend.days[0].weekday
        return index >= 0 && index < backend.days.length ? index : -1
    }
    function move(by, extend) {
        if (!backend.days.length)
            return
        const last = backend.days.length - 1
        if (extend) {
            if (anchor !== backend.from && anchor !== backend.to)
                anchor = backend.to
            const edge = anchor === backend.to ? backend.from : backend.to
            select(anchor, Math.max(0, Math.min(last, edge + by)))
        } else {
            anchor = Math.max(0, Math.min(last, (by < 0 ? backend.from : backend.to) + by))
            select(anchor, anchor)
        }
    }

    // A month's name stands over the first week that starts in it.
    Repeater {
        model: backend.days.filter((day, i) => day.weekday === 0 && day.date.getDate() <= 7 && day.week < map.weeks - 2)
        delegate: Label {
            required property var modelData
            x: map.startX + modelData.week * map.pitch
            y: 0
            text: translator.language && modelData.date.toLocaleString(Qt.locale(), "MMM")
            font.pixelSize: map.labelSize
            color: theme.foreground
            opacity: 0.85
        }
    }
    Repeater {
        model: backend.calendarReady ? [1, 3, 5] : []
        delegate: Label {
            required property int modelData
            x: map.startX - width - 8
            y: 22 + modelData * map.pitch + (map.cell - height) / 2
            text: translator.language && Qt.locale().standaloneDayName(modelData, Locale.ShortFormat)
            font.pixelSize: map.labelSize
            color: theme.foreground
            opacity: 0.85
        }
    }
    Repeater {
        model: backend.days
        delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool chosen: index >= backend.from && index <= backend.to
            x: map.startX + modelData.week * map.pitch
            y: 22 + modelData.weekday * map.pitch
            width: map.cell
            height: map.cell
            radius: Math.min(3, theme.radius)
            color: map.shade(modelData.level)
            border.width: chosen ? 2 : map.hovered === index ? 1 : 0
            border.color: theme.foreground
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        onPositionChanged: mouse => {
            map.hovered = map.indexAt(mouse.x, mouse.y)
            if (pressed && map.hovered >= 0 && map.anchor >= 0)
                map.select(map.anchor, map.hovered)
        }
        onPressed: mouse => {
            const index = map.indexAt(mouse.x, mouse.y)
            if (index < 0)
                return
            map.forceActiveFocus(Qt.MouseFocusReason)
            const start = mouse.modifiers & Qt.ShiftModifier ? (map.anchor >= 0 ? map.anchor : backend.to) : index
            map.select(start, index)
        }
        onExited: map.hovered = -1
    }

    // What the square under the pointer stands for.
    Rectangle {
        readonly property var day: map.hovered >= 0 && map.hovered < backend.days.length ? backend.days[map.hovered] : null
        visible: day !== null
        x: day ? Math.max(0, Math.min(map.width - width, map.startX + day.week * map.pitch - width / 2)) : 0
        y: day ? 22 + day.weekday * map.pitch + (day.weekday < 4 ? map.pitch + 4 : -height - 4) : 0
        width: tip.implicitWidth + 16
        height: tip.implicitHeight + 10
        radius: Math.min(4, theme.radius)
        color: theme.foreground
        Label {
            id: tip
            anchors.centerIn: parent
            font.pixelSize: theme.textSize
            color: theme.background
            text: parent.day && translator.language
                ? qsTr("%Ln contributions", "", parent.day.count) + "  ·  "
                  + parent.day.date.toLocaleDateString(Qt.locale(), Locale.ShortFormat) : ""
        }
    }
}

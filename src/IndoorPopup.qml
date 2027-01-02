import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts 1.12

Popup {
    id: popup
    objectName: "indoorPopup"
    property var bridge
    property var indoor: ({})
    property var report: ({})
    property int mode: 1
    property int page: 0
    property string selected: ""
    property int token: 0
    property int cursor: -1
    property bool loading: false
    readonly property var points: report.points || []
    readonly property color gold: "#ffc34d"
    readonly property color cream: "#fff4e3"
    readonly property color aqua: "#75eadb"
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: parent.width * 0.8
    height: parent.height * 0.8
    modal: true
    focus: true
    padding: 16
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    Overlay.modal: Rectangle { color: "#99030a14" }
    background: Rectangle { color: "#09192f"; radius: 16; border.color: "#8598ae"; border.width: 1 }

    function load(reset) {
        if (reset) {
            cursor = -1
            report = ({})
        }
        loading = true
        bridge.requestIndoorHistory(++token, mode, page, selected)
    }
    function choose(period, month) {
        mode = period
        page = 0
        selected = month || ""
        load(true)
    }
    function value(n, metric) {
        if (n === undefined) return metric ? "--%" : "--°C"
        return metric ? Math.round(n) + "%" : (Math.round(n*10)/10).toFixed(1) + "°C"
    }
    onOpened: choose(1)
    onClosed: { token++; picker.close() }
    Connections {
        target: popup.bridge
        onIndoorHistoryReady: {
            if (arguments[0] !== popup.token) return
            popup.report = arguments[1]
            popup.loading = false
        }
    }
    Timer {
        interval: 30000; repeat: true; running: popup.visible
        onTriggered: if (!popup.loading) popup.load(false)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 5
        RowLayout {
            Layout.fillWidth: true
            Canvas {
                Layout.preferredWidth: 38; Layout.preferredHeight: 36
                onPaint: {
                    var c = getContext("2d")
                    c.strokeStyle = popup.gold; c.lineWidth = 2.5; c.lineJoin = "round"
                    c.beginPath(); c.moveTo(2,17); c.lineTo(18,3); c.lineTo(34,17)
                    c.moveTo(6,14); c.lineTo(6,31); c.lineTo(30,31); c.lineTo(30,14)
                    c.moveTo(14,31); c.lineTo(14,21); c.lineTo(22,21); c.lineTo(22,31); c.stroke()
                }
            }
            Label { text: "Indoor climate"; font.bold: true; font.pixelSize: 26; color: popup.cream; Layout.fillWidth: true }
            Label { text: popup.value(popup.indoor.temperature_c, 0); color: popup.gold; font.bold: true; font.pixelSize: 24 }
            Label { text: popup.value(popup.indoor.humidity_percent, 1); color: popup.aqua; font.bold: true; font.pixelSize: 24; Layout.leftMargin: 15 }
            DashboardButton {
                text: "×"; Accessible.name: "Close indoor climate"; Layout.leftMargin: 14
                Layout.preferredWidth: 42; Layout.preferredHeight: 42
                onClicked: popup.close()
            }
        }
        RowLayout {
            spacing: 2
            Repeater {
                model: ["1 hour", "24 hours", "7 days", "30 days", "Month", "Year"]
                Button {
                    id: tab
                    Layout.fillWidth: true; Layout.preferredWidth: 100; Layout.preferredHeight: 41
                    text: modelData
                    readonly property bool active: popup.mode === index
                    background: Rectangle {
                        radius: 6; border.color: tab.active ? popup.gold : "#576883"
                        color: tab.active ? popup.gold : tab.down ? "#314766" : "#112039"
                    }
                    contentItem: Text {
                        text: tab.text; font.pixelSize: 17; font.bold: tab.active
                        color: tab.active ? "#081830" : popup.cream
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: popup.choose(index)
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Item { Layout.preferredWidth: 80 }
            Item { Layout.fillWidth: true }
            DashboardButton {
                text: "<"; Accessible.name: "Previous period"; enabled: !!popup.report.previous
                Layout.preferredWidth: 48; Layout.preferredHeight: 40
                onClicked: { popup.page++; popup.load(true) }
            }
            DashboardButton {
                Layout.preferredWidth: 315; Layout.preferredHeight: 40
                text: popup.report.title || (popup.loading ? "Loading…" : "History")
                Accessible.name: "Select archive month or year"
                onClicked: picker.open()
            }
            DashboardButton {
                text: ">"; Accessible.name: "Next period"; enabled: !!popup.report.following
                Layout.preferredWidth: 48; Layout.preferredHeight: 40
                onClicked: { popup.page--; popup.load(true) }
            }
            Item { Layout.fillWidth: true }
            DashboardButton {
                text: "Now"; Layout.preferredWidth: 80; Layout.preferredHeight: 40
                onClicked: popup.choose(popup.mode)
            }
        }
        Repeater {
            model: 2
            ColumnLayout {
                id: chart
                readonly property int metric: index
                readonly property color ink: metric ? popup.aqua : popup.gold
                readonly property var summary: (popup.report.stats || [])[metric] || []
                Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredHeight: 120
                spacing: 1
                RowLayout {
                    Label {
                        text: chart.metric ? "Humidity %" : "Temperature °C"
                        color: chart.ink; font.pixelSize: 18; font.bold: true; Layout.fillWidth: true
                    }
                    Repeater {
                        model: ["Min", "Avg", "Max"]
                        Row {
                            spacing: 5; Layout.preferredWidth: 117
                            Label { text: modelData; color: "#c4ccda"; font.pixelSize: 15 }
                            Label { text: popup.value(chart.summary[index], chart.metric); color: chart.ink; font.pixelSize: 16; font.bold: true }
                        }
                    }
                }
                Canvas {
                    id: plot
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 60
                    readonly property var samples: popup.points
                    readonly property int marker: popup.cursor
                    onSamplesChanged: requestPaint()
                    onMarkerChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        var left = 54, right = width - 25, top = 12, bottom = height - 12
                        var dx = (right-left) / Math.max(1, samples.length-1)
                        var m = chart.metric, col = chart.ink.toString()
                        var vals = samples.filter(function(p){return p.values.length}).map(function(p){return p.values[m]})
                        ctx.font = "14px sans-serif"
                        ctx.textBaseline = "middle"
                        if (!vals.length) {
                            ctx.fillStyle = "#bbc9dc"; ctx.textAlign = "center"
                            ctx.fillText(popup.loading ? "Loading…" : "No recorded data", width/2, height/2)
                            return
                        }
                        var low = Math.floor(Math.min.apply(null, vals)), high = Math.ceil(Math.max.apply(null, vals))
                        if (high-low < 2) { low--; high++ }
                        if (m) { low = Math.max(0, low); high = Math.min(100, high) }
                        var ys = []
                        ctx.lineWidth = 1
                        for (var k=0; k<=2; k++) {
                            var y = top + k*(bottom-top)/2
                            ctx.strokeStyle = "#40516a"; ctx.beginPath(); ctx.moveTo(left,y); ctx.lineTo(right,y); ctx.stroke()
                            ctx.textAlign = "right"; ctx.fillStyle = "#fff4e3"
                            ctx.fillText((high-k*(high-low)/2) + (m ? "%" : "°"), left-7, y)
                        }
                        var fade = ctx.createLinearGradient(0,top,0,bottom)
                        fade.addColorStop(0,m ? "rgba(117,234,219,0.28)" : "rgba(255,195,77,0.28)")
                        fade.addColorStop(1,"rgba(9,25,47,0)")
                        for (var i=0; i<samples.length; i++) {
                            var x = left+i*dx
                            if (!samples[i].values.length) continue
                            var h = top + (high-samples[i].values[m])*(bottom-top)/(high-low)
                            ys[i] = h
                            if (ys[i-1] !== undefined) {
                                ctx.beginPath(); ctx.moveTo(x-dx,ys[i-1]); ctx.lineTo(x,h)
                                ctx.strokeStyle = col; ctx.lineWidth = 2; ctx.stroke()
                                ctx.lineTo(x,bottom); ctx.lineTo(x-dx,bottom); ctx.closePath()
                                ctx.fillStyle = fade; ctx.fill()
                            }
                            ctx.fillStyle = col; ctx.beginPath(); ctx.arc(x,h,3,0,Math.PI*2); ctx.fill()
                        }
                        if (marker >= 0 && marker < samples.length) {
                            var mx = left+marker*dx
                            ctx.strokeStyle = "#fff4e3"; ctx.lineWidth = 1
                            ctx.beginPath()
                            for (var j=0; j<height; j+=7) {ctx.moveTo(mx,j); ctx.lineTo(mx,j+4)}
                            ctx.stroke()
                            var bx = mx < width/2 ? mx+8 : mx-82
                            var by = Math.max(1,Math.min(height-26,(ys[marker] || height/2)-13))
                            ctx.fillStyle = "#112039"; ctx.fillRect(bx,by,74,25)
                            ctx.strokeStyle = col; ctx.strokeRect(bx,by,74,25)
                            ctx.fillStyle = "#fff4e3"; ctx.textAlign = "center"
                            ctx.fillText(popup.value(samples[marker].values[m],m),bx+37,by+13)
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; preventStealing: true
                        function inspect(x) {
                            var last = popup.points.length-1
                            if (last >= 0) popup.cursor = Math.max(0,Math.min(last,Math.round((x-54)*last/(width-79))))
                        }
                        onPressed: inspect(mouse.x)
                        onPositionChanged: if (pressed) inspect(mouse.x)
                    }
                }
            }
        }
        Item {
            Layout.fillWidth: true; Layout.preferredHeight: 19
            Repeater {
                model: popup.points
                Label {
                    readonly property int stride: [2,4,4,5,5,1][popup.mode]
                    visible: index % stride === 0 && text !== ""
                    text: modelData.label; color: "#e1e9f4"; font.pixelSize: 14
                    x: 54 + (index + (popup.mode === 2 ? 1.5 : 0)) * (parent.width-79)/Math.max(1,popup.points.length-1) - width/2
                }
            }
        }
        Label {
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
            color: popup.cream; font.pixelSize: 14
            text: popup.report.warning || (popup.points[popup.cursor] ? popup.points[popup.cursor].detail :
                  popup.mode === 2 ? "Sunrise   ·   Day peak   ·   Sunset   ·   Night" : "Touch or drag to inspect both readings")
        }
    }
    Popup {
        id: picker
        parent: Overlay.overlay; anchors.centerIn: parent
        modal: true; focus: true; width: 310; height: 330
        background: Rectangle { color: "#10213a"; border.color: popup.gold; radius: 12 }
        ColumnLayout {
            anchors.fill: parent
            RowLayout {
                Label { text: popup.mode === 5 ? "Select year" : "Select month"; color: popup.cream; font.pixelSize: 19; Layout.fillWidth: true }
                DashboardButton { text: "×"; onClicked: picker.close() }
            }
            ListView {
                id: months
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; spacing: 3
                model: {
                    var all = popup.report.months || []
                    if (popup.mode !== 5) return all
                    var years = []
                    all.forEach(function(s){ if (years.indexOf(s.slice(0,4)) < 0) years.push(s.slice(0,4)) })
                    return years
                }
                Label { anchors.centerIn: parent; visible: !months.count; text: "No archives yet"; color: popup.cream }
                delegate: DashboardButton {
                    width: months.width
                    text: modelData.length === 4 ? modelData : Qt.formatDate(new Date(modelData.slice(0,4), Number(modelData.slice(5))-1, 1), "MMMM yyyy")
                    onClicked: {
                        var key = modelData
                        picker.close()
                        if (key.length === 4) popup.choose(5,key+"-01")
                        else popup.choose(4,key)
                    }
                }
            }
        }
    }
}

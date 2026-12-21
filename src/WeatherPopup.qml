import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts 1.12

Popup {
    id: popup
    property var weather: ({})
    property var bridge
    property var forecast: []
    property string forecastRevision: ""
    property string currentHour: ""
    property double currentHourEpoch: 0
    property bool staleForecast: false
    property string refreshMessage: ""
    readonly property color cream: "#fff4e3"
    readonly property color gold: "#ffc968"
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: parent.width * 0.8
    height: parent.height * 0.8
    padding: 18
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    Overlay.modal: Rectangle { color: "#66030a14" }
    background: Rectangle { color: "#a80a1931"; radius: 16; border.color: popup.gold; border.width: 2; GlossSheen {} }

    function updateForecast() {
        var revision = (weather.fetched_at || "") + ":" + currentHourEpoch
        if (revision !== forecastRevision) {
            forecastRevision = revision
            var source = weather.hourly || []
            var upcoming = []
            for (var i = 0; i < source.length; ++i) {
                var stamp = source[i].timestamp !== undefined ? Number(source[i].timestamp) : Date.parse(source[i].time) / 1000
                if (!isNaN(stamp) && stamp >= currentHourEpoch) upcoming.push(source[i])
            }
            staleForecast = upcoming.length === 0 && source.length > 0
            forecast = staleForecast ? source.slice(-24) : upcoming.slice(0, 24)
            if (popup.visible) positionTimer.restart()
        }
    }
    function jumpToCurrentHour() {
        var now = new Date()
        currentHour = Qt.formatDateTime(now, "yyyy-MM-dd") + "T" + Qt.formatDateTime(now, "hh")
        currentHourEpoch = Math.floor(now.getTime() / 3600000) * 3600
        updateForecast()
        for (var i = 0; i < forecast.length; ++i) {
            if (forecast[i].time && forecast[i].time.slice(0, 13) === currentHour) {
                forecastList.forceLayout()
                forecastList.positionViewAtIndex(i, ListView.Beginning)
                return
            }
        }
        forecastList.positionViewAtBeginning()
    }
    onWeatherChanged: updateForecast()
    onOpened: { jumpToCurrentHour(); positionTimer.restart() }
    Timer { id: positionTimer; interval: 150; repeat: false; onTriggered: popup.jumpToCurrentHour() }
    Timer {
        interval: 60000; repeat: true; running: popup.visible
        onTriggered: {
            var now = new Date()
            popup.currentHour = Qt.formatDateTime(now, "yyyy-MM-dd") + "T" + Qt.formatDateTime(now, "hh")
            popup.currentHourEpoch = Math.floor(now.getTime() / 3600000) * 3600
            popup.updateForecast()
        }
    }

    contentItem: ColumnLayout {
        spacing: 8
        Item {
            Layout.fillWidth: true; Layout.minimumHeight: 62; Layout.preferredHeight: 62; Layout.maximumHeight: 62
            Canvas {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.top
                width: Math.min(parent.width - 110, 510); height: 28
                onPaint: {
                    var c = getContext("2d"), w = width
                    c.clearRect(0, 0, width, height); c.strokeStyle = "#d8ae68"; c.lineWidth = 1.5
                    c.beginPath(); c.moveTo(0, 26); c.lineTo(w * 0.26, 26)
                    c.quadraticCurveTo(w * 0.32, 25, w * 0.34, 20)
                    c.bezierCurveTo(w * 0.37, 10, w * 0.46, 10, w * 0.5, 2)
                    c.bezierCurveTo(w * 0.54, 10, w * 0.63, 10, w * 0.66, 20)
                    c.quadraticCurveTo(w * 0.68, 25, w * 0.74, 26); c.lineTo(w, 26); c.stroke()
                    c.fillStyle = "#ffc968"; c.beginPath(); c.arc(w * 0.5, 19, 5, Math.PI, 2 * Math.PI); c.fill()
                    c.fillRect(w * 0.5 - 8, 19, 16, 5)
                    c.fillRect(w * 0.5 - 12, 14, 2, 10); c.fillRect(w * 0.5 + 10, 14, 2, 10)
                }
            }
            Label { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; text: "Weather"; color: popup.cream; font.pixelSize: 28; font.bold: true }
            Button {
                id: closeWeather
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: 48; height: 48; text: "×"
                Accessible.name: "Close weather"
                onClicked: popup.close()
                background: Rectangle { radius: 8; color: closeWeather.down ? "#66533d" : "transparent" }
                contentItem: Text { text: closeWeather.text; color: popup.cream; font.pixelSize: 36; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.minimumHeight: 120; Layout.preferredHeight: 120; Layout.maximumHeight: 120
            radius: 12; color: "#880d1d35"; border.color: popup.gold; border.width: 2
            RowLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 15
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    RowLayout {
                        Layout.fillWidth: true; spacing: 7
                        Canvas {
                            Layout.preferredWidth: 22; Layout.preferredHeight: 29
                            onPaint: {
                                var c = getContext("2d"); c.clearRect(0, 0, width, height); c.save(); c.scale(width / 22, height / 29)
                                c.fillStyle = "#ffc968"; c.beginPath(); c.moveTo(11, 28); c.bezierCurveTo(8, 22, 2, 17, 2, 10)
                                c.arc(11, 10, 9, Math.PI, 0); c.bezierCurveTo(20, 17, 14, 22, 11, 28); c.closePath(); c.fill()
                                c.fillStyle = "#0d1d35"; c.beginPath(); c.arc(11, 10, 3.2, 0, 2 * Math.PI); c.fill(); c.restore()
                            }
                        }
                        Label { text: (popup.weather.location || {}).name || "Location unavailable"; color: popup.cream; font.pixelSize: 22; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                    Label { text: "Currently"; color: "#d8cbb8"; font.pixelSize: 16 }
                    Label { text: popup.weather.current ? popup.weather.current.condition : "Weather unavailable"; color: popup.cream; font.pixelSize: 25; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                }
                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: "#8e7753" }
                DashboardIcon { category: "weather"; weatherCode: popup.weather.current ? popup.weather.current.weather_code : null; layeredClouds: true; Layout.preferredWidth: 115; Layout.preferredHeight: 95 }
                Label { text: popup.weather.current && popup.weather.current.temperature_c !== undefined ? popup.weather.current.temperature_c + "°C" : "--°C"; color: popup.cream; font.pixelSize: 48; font.bold: true; Layout.preferredWidth: 170; horizontalAlignment: Text.AlignHCenter }
            }
        }
        Label {
            text: popup.staleForecast ? "Cached forecast (out of date)" : "Next 24 hours (hourly)"
            color: popup.cream; font.pixelSize: 21; font.bold: true; Layout.fillWidth: true
        }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 110; Layout.preferredHeight: 125; Layout.maximumHeight: 145
            ListView {
                id: forecastList
                anchors.fill: parent; orientation: ListView.Horizontal; spacing: 8; clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: popup.forecast
                delegate: Rectangle {
                    width: 108; height: forecastList.height
                    radius: 10
                    property bool current: modelData.timestamp !== undefined ? Number(modelData.timestamp) === popup.currentHourEpoch : modelData.time && modelData.time.slice(0, 13) === popup.currentHour
                    color: current ? "#ef51442f" : "#e817263d"
                    border.color: current ? popup.gold : "#65758a"; border.width: current ? 2 : 1
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 7; spacing: 2
                        Label { text: modelData.time ? modelData.time.slice(11, 16) : "--:--"; color: popup.cream; font.pixelSize: 17; font.bold: true; Layout.alignment: Qt.AlignHCenter }
                        DashboardIcon { category: "weather"; weatherCode: modelData.weather_code; layeredClouds: true; Layout.preferredWidth: 65; Layout.preferredHeight: 52; Layout.alignment: Qt.AlignHCenter }
                        Label { text: modelData.temperature_c !== undefined ? modelData.temperature_c + "°C" : "--°C"; color: popup.cream; font.pixelSize: 21; font.bold: true; Layout.alignment: Qt.AlignHCenter }
                    }
                }
            }
            Label { anchors.centerIn: parent; visible: popup.forecast.length === 0; text: "Hourly forecast unavailable"; color: popup.cream }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: popup.gold }
            Button {
                id: refreshWeather
                Layout.preferredWidth: 42; Layout.preferredHeight: 42
                Accessible.name: "Refresh weather"
                onClicked: {
                    popup.refreshMessage = popup.bridge.requestWeatherRefresh() ? "Refresh requested…" : "Could not request refresh"
                    clearRefreshMessage.restart()
                }
                background: Rectangle { color: refreshWeather.down ? "#66533d" : "transparent"; radius: 8 }
                contentItem: Text { text: "↻"; color: popup.gold; font.pixelSize: 28; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            }
            Label {
                text: popup.refreshMessage || ((popup.weather.refresh_status || {}).state === "fetching" ? "Refreshing…" : (popup.weather.refresh_status || {}).state === "failed" ? "Refresh failed; showing cached weather" : popup.weather.fetched_at ? (popup.weather.age_minutes !== undefined ? "Updated " + popup.weather.age_minutes + " minutes ago" : "Updated " + popup.weather.fetched_at) : "No cached forecast")
                color: popup.cream; font.pixelSize: 14
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: popup.gold }
        }
    }
    Timer { id: clearRefreshMessage; interval: 5000; repeat: false; onTriggered: popup.refreshMessage = "" }
}

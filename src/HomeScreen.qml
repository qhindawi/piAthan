import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts 1.12

ColumnLayout {
    id: home
    property var host
    property var info: host.dashboardData || ({})
    readonly property var indoor: home.info.indoor || ({})
    property var quran: host.quran || ({})
    property color gold: "#ffc34d"
    property color cream: "#fff4e3"
    readonly property string albumName: home.quran.album || ""
    readonly property int albumSeparator: albumName.indexOf(" - ")
    readonly property string reciterName: albumSeparator >= 0 ? albumName.slice(0, albumSeparator) : albumName
    readonly property string recitationName: albumSeparator >= 0 ? albumName.slice(albumSeparator + 3) : ""
    readonly property string suraTitle: home.quran.title || ""
    function previousTap() {
        if (previousTapTimer.running) {
            previousTapTimer.stop()
            host.request("quran_previous_track")
        } else {
            previousTapTimer.album = home.quran.album || ""
            previousTapTimer.track = home.quran.track || ""
            previousTapTimer.start()
        }
    }
    function playbackTime(value) {
        if (value === undefined || value === null || isNaN(Number(value))) return "--:--"
        var s = Math.max(0, Math.floor(Number(value)))
        return (s >= 3600 ? Math.floor(s / 3600) + ":" + ("0" + Math.floor(s / 60) % 60).slice(-2) : Math.floor(s / 60)) + ":" + ("0" + s % 60).slice(-2)
    }
    Timer {
        id: previousTapTimer; interval: 600; repeat: false
        property string album: ""; property string track: ""
        onTriggered: if (album === home.quran.album && track === home.quran.track) host.request("quran_restart_track")
    }
    onQuranChanged: {
        if (seekSlider.pending && (home.quran.seek_ack_id === seekSlider.pendingId ||
                home.quran.album !== seekSlider.seekAlbum || home.quran.track !== seekSlider.seekTrack)) {
            seekSlider.pending = false
            seekTimeout.stop()
        }
        if (!seekSlider.dragging && !seekSlider.pending)
            seekSlider.value = Math.max(0, Math.min(seekSlider.to, Number(home.quran.position) || 0))
    }
    Timer { id: seekTimeout; interval: 15000; repeat: false; onTriggered: { seekSlider.pending = false; seekSlider.value = Math.max(0, Math.min(seekSlider.to, Number(home.quran.position) || 0)) } }
    spacing: 8

    RowLayout {
        Layout.fillWidth: true; Layout.minimumHeight: 85; Layout.preferredHeight: 85; Layout.maximumHeight: 85; spacing: 13
        Label { text: home.info.clock || "--:--"; color: home.cream; font.pixelSize: 66; font.bold: true; Layout.preferredWidth: 220; horizontalAlignment: Text.AlignHCenter }
        Rectangle { color: home.gold; Layout.preferredWidth: 1; Layout.preferredHeight: 55 }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 2
            RowLayout {
                Layout.fillWidth: true; spacing: 9
                DateIcon { kind: "hijri"; Layout.preferredWidth: 27; Layout.preferredHeight: 27 }
                Label { text: home.info.schedule && home.info.schedule.hijri ? home.info.schedule.hijri.day + " " + home.info.schedule.hijri.month + " " + home.info.schedule.hijri.year + " AH" : "Hijri date unavailable"; color: home.cream; font.pixelSize: 20; elide: Text.ElideRight; Layout.fillWidth: true }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 9
                DateIcon { kind: "calendar"; Layout.preferredWidth: 27; Layout.preferredHeight: 27 }
                Label { id: gregorianDate; text: home.info.date || ""; color: home.cream; font.pixelSize: 19; elide: Text.ElideRight; Layout.fillWidth: true }
            }
            Item {
                Layout.fillWidth: true; Layout.preferredHeight: 1
                Rectangle {
                    width: gregorianDate.x + Math.min(gregorianDate.contentWidth, gregorianDate.width)
                    height: parent.height
                    color: home.gold; opacity: 0.35
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 9
                DateIcon { kind: "sunrise"; Layout.preferredWidth: 27; Layout.preferredHeight: 23 }
                Label {
                    text: home.info.sunrise || "--:--"; color: home.cream; font.pixelSize: 18
                    Accessible.name: home.info.sunrise ? "Sunrise " + home.info.sunrise : "Sunrise unavailable"
                }
            }
        }
        Rectangle { color: home.gold; Layout.preferredWidth: 1; Layout.preferredHeight: 55 }
        Item {
            Layout.preferredWidth: 250; Layout.fillHeight: true
            RowLayout {
                anchors.fill: parent
                WeatherIcon { weatherCode: home.info.weather && home.info.weather.current ? home.info.weather.current.weather_code : null; Layout.preferredWidth: 68; Layout.preferredHeight: 64 }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: home.info.weather && home.info.weather.current ? home.info.weather.current.temperature_c + "°C" : "--°C"; color: home.cream; font.pixelSize: 30; font.bold: true }
                    Label { text: home.info.weather && home.info.weather.current ? home.info.weather.current.condition + " · " + ((home.info.weather.location || {}).name || "") : "Weather unavailable"; color: home.cream; font.pixelSize: 15; elide: Text.ElideRight; Layout.fillWidth: true }
                }
            }
            MouseArea { anchors.fill: parent; onClicked: host.openWeather() }
        }
        Rectangle { color: home.gold; Layout.preferredWidth: 1; Layout.preferredHeight: 55 }
        Item {
            Layout.preferredWidth: 185; Layout.fillHeight: true
            RowLayout {
                anchors.fill: parent
                spacing: 10
                Canvas {
                    Layout.preferredWidth: 50; Layout.preferredHeight: 50
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = home.gold
                        ctx.lineWidth = 3.5
                        ctx.lineJoin = "round"
                        ctx.lineCap = "round"
                        ctx.beginPath()
                        ctx.moveTo(3, 24); ctx.lineTo(25, 5); ctx.lineTo(47, 24)
                        ctx.moveTo(9, 19); ctx.lineTo(9, 44); ctx.lineTo(41, 44); ctx.lineTo(41, 19)
                        ctx.moveTo(20, 44); ctx.lineTo(20, 30); ctx.lineTo(30, 30); ctx.lineTo(30, 44)
                        ctx.stroke()
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Label {
                        text: (home.indoor.temperature_c === undefined ? "--" : (Math.round(home.indoor.temperature_c * 10) / 10).toFixed(1)) + "°C"
                        Accessible.name: "Indoor temperature " + text
                        color: home.cream; font.pixelSize: 30; font.bold: true
                    }
                    RowLayout {
                        spacing: 7
                        Canvas {
                            Layout.preferredWidth: 17; Layout.preferredHeight: 21
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = home.gold
                                ctx.lineWidth = 2
                                ctx.beginPath()
                                ctx.moveTo(8.5, 2)
                                ctx.bezierCurveTo(6, 6, 2, 10, 2, 13)
                                ctx.bezierCurveTo(2, 22, 15, 22, 15, 13)
                                ctx.bezierCurveTo(15, 10, 11, 6, 8.5, 2)
                                ctx.stroke()
                            }
                        }
                        Label {
                            text: (home.indoor.humidity_percent === undefined ? "--" : Math.round(home.indoor.humidity_percent)) + "%"
                            Accessible.name: "Indoor humidity " + text
                            color: home.cream; font.pixelSize: 19
                        }
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                Accessible.name: "Indoor climate history"
                Accessible.role: Accessible.Button
                onClicked: host.openIndoor()
            }
        }
    }
    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#5e687c" }
    RowLayout {
        Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 230; Layout.preferredHeight: 330; spacing: 10
        Item {
            id: nextPanel
            Layout.preferredWidth: parent.width * 0.43; Layout.fillHeight: true; Layout.minimumHeight: 230
            Canvas {
                id: archCanvas
                anchors.fill: parent
                property url dawnImage: Qt.resolvedUrl("../assets/prayer-dawn.png")
                Component.onCompleted: loadImage(dawnImage)
                onImageLoaded: requestPaint()
                onPaint: {
                    var c = getContext("2d"), w = width, h = height
                    c.clearRect(0,0,w,h); c.beginPath(); c.moveTo(3,h-16); c.lineTo(3,h*0.42)
                    c.quadraticCurveTo(3,h*0.27,w*0.12,h*0.24)
                    c.bezierCurveTo(w*0.17,h*0.10,w*0.40,h*0.10,w*0.50,4)
                    c.bezierCurveTo(w*0.60,h*0.10,w*0.83,h*0.10,w*0.88,h*0.24)
                    c.quadraticCurveTo(w-3,h*0.27,w-3,h*0.42); c.lineTo(w-3,h-16)
                    c.quadraticCurveTo(w-3,h-3,w-18,h-3); c.lineTo(18,h-3); c.quadraticCurveTo(3,h-3,3,h-16)
                    c.closePath(); c.fillStyle="#0a1931"; c.fill()
                    c.save(); c.clip()
                    if (isImageLoaded(dawnImage)) {
                        // Scale both dimensions together and crop at the sides.
                        var sceneWidth = w * 2.35
                        var sceneHeight = sceneWidth * 701 / 2243
                        c.drawImage(dawnImage, (w - sceneWidth) / 2, h - sceneHeight - 3, sceneWidth, sceneHeight)
                    }
                    c.restore(); c.lineWidth=4; c.strokeStyle="#e5ad4c"; c.stroke()
                }
            }
            Image {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.top; anchors.topMargin: 12
                width: 52; height: 62; fillMode: Image.PreserveAspectFit
                source: "../assets/fanoos.png"
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.top; anchors.topMargin: Math.max(74, parent.height * 0.21); spacing: 2; width: parent.width - 24
                Label { width: parent.width; text: home.info.showDuha ? "Duha" : (home.info.nextName || "Unavailable"); horizontalAlignment: Text.AlignHCenter; color: home.gold; font.pixelSize: 40; font.bold: true }
                Label { width: parent.width; text: home.info.showDuha ? "time in" : (home.info.nextName ? "Prayer in" : "Next prayer"); horizontalAlignment: Text.AlignHCenter; color: home.cream; font.pixelSize: 26 }
                Text { width: parent.width; height: 76; text: home.info.countdown || "--:--:--"; color: home.cream; font.pixelSize: 66; minimumPixelSize: 28; fontSizeMode: Text.HorizontalFit; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            }
            VolumeButton {
                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.leftMargin: 14; anchors.bottomMargin: 14
                accessibleLabel: "Prayer volume"
                level: host.audio.profiles && host.audio.profiles.athan !== undefined ? host.audio.profiles.athan : -1
                onRefreshRequested: host.request("volume_profiles_status")
                onSetLevel: host.request("volume_profile_set", { profile: "athan", value: value })
            }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 230; color: "#111e34"; radius: 13; border.color: "#6e7888"; clip: true
            ColumnLayout {
                anchors.fill: parent; spacing: 0
                Item {
                    Layout.fillWidth: true; Layout.preferredHeight: 46
                    Row {
                        id: prayerHeaderRow
                        anchors.left: parent.left; anchors.leftMargin: 24
                        anchors.verticalCenter: parent.verticalCenter; spacing: 0
                        Label { id: prayerHeading; text: "Prayer"; color: home.gold; font.pixelSize: 23; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                        Button {
                            id: retryArrow
                            anchors.verticalCenter: parent.verticalCenter
                            width: 44; height: 44; padding: 0
                            visible: host.scheduleFetchFailed || host.scheduleRetryBusy || host.scheduleFetchSucceeded
                            enabled: host.scheduleFetchFailed && !!host.scheduleToken && !host.scheduleRetryBusy
                            hoverEnabled: true
                            readonly property string actionHint: retryInfo.retriesExhausted ? "Start a new retry cycle" : "Retry now"
                            Accessible.name: host.scheduleFetchSucceeded ? "Prayer times updated"
                                : host.scheduleRetryBusy ? "Fetching prayer times" : actionHint
                            onClicked: host.retrySchedule()
                            background: Item {}
                            contentItem: Item {
                                Canvas {
                                    id: arrowDrawing
                                    visible: !host.scheduleFetchSucceeded
                                    anchors.centerIn: parent; width: 26; height: 26
                                    opacity: retryArrow.down ? 0.7 : 1
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.strokeStyle = home.gold; ctx.fillStyle = home.gold
                                        ctx.lineWidth = 2.4; ctx.lineCap = "round"
                                        ctx.beginPath(); ctx.arc(13, 13, 8.5, 0.4, 5.85); ctx.stroke()
                                        ctx.beginPath(); ctx.moveTo(16, 10); ctx.lineTo(22.8, 12.5)
                                        ctx.lineTo(23, 5); ctx.closePath(); ctx.fill()
                                    }
                                    NumberAnimation {
                                        target: arrowDrawing; property: "rotation"
                                        running: host.scheduleRetryBusy; from: 0; to: 360
                                        duration: 950; loops: Animation.Infinite
                                        onStopped: arrowDrawing.rotation = 0
                                    }
                                }
                                Canvas {
                                    anchors.centerIn: parent; width: 26; height: 26
                                    visible: host.scheduleFetchSucceeded
                                    onVisibleChanged: if (visible) requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.strokeStyle = "#71d9a0"; ctx.lineWidth = 2.2
                                        ctx.lineCap = "round"; ctx.lineJoin = "round"
                                        ctx.beginPath(); ctx.arc(13, 13, 10, 0, 2 * Math.PI); ctx.stroke()
                                        ctx.beginPath(); ctx.moveTo(8, 13); ctx.lineTo(11.5, 16.5)
                                        ctx.lineTo(18, 9.5); ctx.stroke()
                                    }
                                }
                            }
                        }
                    }
                    Button {
                        id: retryInfo
                        anchors.left: prayerHeaderRow.right; anchors.leftMargin: -12; anchors.top: parent.top
                        width: 32; height: retriesExhausted ? parent.height : 32; padding: 0
                        visible: host.scheduleFetchFailed || host.scheduleRequestPending
                            || (host.scheduleRetryBusy && statusInfo.attempt > 1)
                        hoverEnabled: true
                        readonly property var statusInfo: host.scheduleStatus
                        readonly property bool retriesExhausted: !host.scheduleRequestPending && statusInfo.state === "failed"
                            && statusInfo.max_attempts > 0 && statusInfo.attempt === statusInfo.max_attempts
                        readonly property string attemptText: statusInfo.attempt && statusInfo.max_attempts
                            ? "Attempt " + statusInfo.attempt + " of " + statusInfo.max_attempts
                            : "Attempt number unavailable"
                        readonly property string nextAttemptText: host.scheduleRequestPending ? "Retry requested"
                            : statusInfo.state === "fetching" ? "Fetch in progress"
                            : statusInfo.next_retry ? "Next attempt at " + statusInfo.next_retry.slice(11, 16)
                            : statusInfo.state === "ready" ? "Schedule up to date" : "No further attempt scheduled in this cycle"
                        Accessible.name: retriesExhausted ? "All schedule fetch attempts failed" : "Retry information"
                        Accessible.description: attemptText + ". " + nextAttemptText
                        background: Item {}
                        contentItem: Item {
                            Rectangle {
                                id: infoGlyph
                                anchors.left: parent.left; anchors.top: parent.top; anchors.leftMargin: 1; anchors.topMargin: 3
                                width: 17; height: 17; radius: 9
                                color: retryInfo.down ? "#55452e" : "#111e34"; border.color: home.gold
                                Text {
                                    anchors.centerIn: parent; text: "i"; color: home.gold
                                    font.pixelSize: 13; font.bold: true
                                }
                            }
                            Canvas {
                                anchors.horizontalCenter: infoGlyph.horizontalCenter
                                anchors.top: infoGlyph.bottom; anchors.topMargin: 3
                                width: infoGlyph.width; height: infoGlyph.height
                                visible: retryInfo.retriesExhausted
                                onVisibleChanged: if (visible) requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = "#ff6767"; ctx.beginPath()
                                    ctx.moveTo(width / 2, 0); ctx.lineTo(width, height)
                                    ctx.lineTo(0, height); ctx.closePath(); ctx.fill()
                                    ctx.fillStyle = "#111e34"
                                    ctx.fillRect(width / 2 - 1, 6, 2, 5)
                                    ctx.fillRect(width / 2 - 1, 13, 2, 2)
                                }
                            }
                        }
                        ToolTip {
                            id: retryTip
                            parent: retryInfo
                            x: infoGlyph.x + infoGlyph.width + 6
                            y: infoGlyph.y + (infoGlyph.height - height) / 2
                            readonly property bool showArrowHint: retryArrow.enabled && retryArrow.hovered && !retryInfo.hovered
                            visible: retryInfo.visible && (showArrowHint || retryInfo.hovered || touchTip.running)
                            closePolicy: Popup.NoAutoClose
                            margins: 8; padding: 10
                            text: showArrowHint ? retryArrow.actionHint : retryInfo.attemptText + "\n" + retryInfo.nextAttemptText
                            background: Rectangle {
                                radius: 10; color: "#ed2a2734"; border.color: "#df9f88"; border.width: 1
                            }
                            contentItem: Label {
                                text: retryTip.text
                                color: "#fff0e4"; font.pixelSize: 14; wrapMode: Text.Wrap
                            }
                        }
                        onClicked: touchTip.restart()
                        onVisibleChanged: if (!visible) touchTip.stop()
                        Timer { id: touchTip; interval: 4000 }
                    }
                    Item {
                        id: mosqueHeader
                        anchors.left: prayerHeaderRow.left
                        // 44 px for the arrow plus the info button's 20 px overhang.
                        anchors.leftMargin: prayerHeading.width + 64 + 8
                        anchors.right: parent.right; anchors.rightMargin: 16
                        anchors.top: parent.top; anchors.bottom: parent.bottom
                        readonly property string name: (home.info.schedule || {}).mosque_name || ""
                        readonly property int separator: name.search(/\s+[-\u2013\u2014]\s+/)
                        visible: name.length > 0 && width > 40
                        Column {
                            id: mosqueLabels
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, Math.min(parent.width - 39,
                                Math.ceil(Math.max(mosquePrimary.implicitWidth, mosqueSecondary.implicitWidth))))
                            Text {
                                id: mosquePrimary
                                width: parent.width; textFormat: Text.PlainText
                                text: mosqueHeader.separator < 0 ? mosqueHeader.name : mosqueHeader.name.slice(0, mosqueHeader.separator)
                                font.pixelSize: 16; font.weight: Font.DemiBold; color: home.cream
                                elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                            }
                            Text {
                                id: mosqueSecondary
                                width: parent.width; visible: text.length > 0; textFormat: Text.PlainText
                                text: mosqueHeader.separator < 0 ? "" : mosqueHeader.name.slice(mosqueHeader.separator).replace(/^\s+[-\u2013\u2014]\s+/, "")
                                font.pixelSize: 13; color: "#cec9bd"
                                elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                            }
                        }
                        Canvas {
                            anchors.right: mosqueLabels.left; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter; width: 31; height: 30
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = home.gold; ctx.lineWidth = 1.5
                                ctx.lineJoin = "round"; ctx.lineCap = "round"
                                // Dome, prayer hall and three arched openings.
                                ctx.beginPath(); ctx.moveTo(2, 27); ctx.lineTo(2, 17)
                                ctx.lineTo(23, 17); ctx.moveTo(4, 17)
                                ctx.bezierCurveTo(4, 11, 12, 12, 13, 6)
                                ctx.bezierCurveTo(14, 12, 22, 11, 22, 17)
                                for (var x = 5; x <= 17; x += 6) {
                                    ctx.moveTo(x, 27); ctx.lineTo(x, 22)
                                    ctx.arc(x + 2, 22, 2, Math.PI, 2 * Math.PI)
                                    ctx.lineTo(x + 4, 27)
                                }
                                // One slim minaret with a balcony and a pointed cap.
                                ctx.moveTo(24, 27); ctx.lineTo(24, 10)
                                ctx.moveTo(28, 27); ctx.lineTo(28, 10)
                                ctx.moveTo(23, 10); ctx.lineTo(29, 10)
                                ctx.moveTo(24, 9); ctx.lineTo(24, 6); ctx.lineTo(26, 2)
                                ctx.lineTo(28, 6); ctx.lineTo(28, 9)
                                ctx.moveTo(1, 27); ctx.lineTo(29, 27); ctx.stroke()
                            }
                        }
                    }
                }
                Repeater {
                    model: home.info.rows || []
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        color: modelData.name === home.info.nextName ? "#55452e" : "transparent"
                        Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: "#626376" }
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 17; anchors.rightMargin: 12; spacing: 8
                            PrayerIcon { prayer: modelData.name; Layout.preferredWidth: 38; Layout.preferredHeight: 38 }
                            Label { text: modelData.name; color: home.cream; font.pixelSize: 23; font.bold: true; Layout.preferredWidth: 100 }
                            Label { text: modelData.relative_day ? modelData.relative_day + " at" : "unavailable"; color: home.cream; font.pixelSize: 14; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
                            Label { text: modelData.time || "--:--"; color: home.cream; font.pixelSize: 25; font.bold: true; Layout.preferredWidth: 80; horizontalAlignment: Text.AlignRight }
                            Label { text: modelData.first_athan ? "First Athan\n" + modelData.first_athan.time : ""; color: home.cream; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; Layout.preferredWidth: 76 }
                        }
                    }
                }
            }
        }
    }
    Rectangle {
        Layout.fillWidth: true; Layout.minimumHeight: 112; Layout.preferredHeight: 112; Layout.maximumHeight: 112; color: "#111d32"; radius: 14; border.color: "#78808f"
        Item {
            anchors.fill: parent; anchors.margins: 10
            Rectangle {
                id: cover
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                width: 85; height: 85; radius: 6; color: "#27354b"; border.color: home.gold
                Image { anchors.fill: parent; anchors.margins: 3; fillMode: Image.PreserveAspectFit; source: home.quran.artwork ? "file://" + home.quran.artwork : "" }
                Label { anchors.centerIn: parent; visible: !home.quran.artwork; text: "Qur’an"; color: home.gold }
                MouseArea { anchors.fill: parent; onClicked: host.openQuran() }
            }
            Rectangle { id: coverDivider; anchors.left: cover.right; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 75; color: home.gold }
            Item {
                id: titleBlock
                anchors.left: coverDivider.right; anchors.leftMargin: 12; anchors.right: playback.left; anchors.rightMargin: 12; anchors.top: parent.top; anchors.bottom: progressRow.top
                Column {
                    anchors.top: parent.top; width: parent.width; spacing: 0
                    Label { width: parent.width; text: home.reciterName || (home.quran.library_scanning ? "" : "No folder selected"); color: home.cream; font.pixelSize: 16; elide: Text.ElideRight }
                    Label { width: parent.width; visible: !!home.recitationName; text: home.recitationName; color: home.cream; font.pixelSize: 15; elide: Text.ElideRight }
                    Label { width: parent.width; text: home.suraTitle || (home.quran.library_scanning ? "Audios are being scanned" : (home.quran.library_scan_error || "No track selected")); color: home.cream; font.pixelSize: home.quran.library_scanning && !home.suraTitle ? 18 : 24; font.bold: true; elide: Text.ElideRight; transform: Translate { x: home.suraTitle ? -4 : 0; y: home.suraTitle ? 5 : 0 } }
                    Label { width: parent.width; visible: !!home.quran.library_scanning && !!home.quran.title; text: "Checking for audio updates…"; color: home.gold; font.pixelSize: 11; elide: Text.ElideRight }
                }
                MouseArea { anchors.fill: parent; onClicked: host.openQuran() }
            }
            RowLayout {
                id: playback
                x: (coverDivider.x + playbackDivider.x - width - 14 - repeatModeButton.width) / 2 + 62
                anchors.top: coverDivider.top; anchors.topMargin: 1
                spacing: 5
                    Repeater {
                        model: 3
                        Button {
                            id: playbackButton
                            Layout.preferredWidth: index === 1 ? 60 : 56; Layout.preferredHeight: index === 1 ? 60 : 56; Layout.alignment: Qt.AlignTop; padding: 0
                            Accessible.name: index === 0 ? "Previous track or restart" : (index === 1 ? (home.quran.playing ? "Pause" : "Play") : "Next track")
                            onClicked: {
                                if (index === 0) home.previousTap()
                                else {
                                    previousTapTimer.stop()
                                    host.request(index === 1 ? (home.quran.playing ? "quran_pause" : "quran_play") : "quran_next")
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: index === 0
                                onClicked: home.previousTap()
                                onDoubleClicked: {
                                    previousTapTimer.stop()
                                    host.request("quran_previous_track")
                                }
                            }
                            background: Rectangle { radius: width/2; color: index === 1 ? "#ffc354" : "#101d33"; border.color: home.gold; border.width: 2 }
                            contentItem: Item {
                                Canvas {
                                    anchors.centerIn: parent; width: 30; height: 30
                                    property int buttonIndex: index
                                    property bool playing: !!home.quran.playing
                                    onPlayingChanged: requestPaint()
                                    onPaint: {
                                        var c = getContext("2d")
                                        c.clearRect(0, 0, width, height)
                                        c.fillStyle = buttonIndex === 1 ? "#081830" : home.cream
                                        if (buttonIndex === 1 && playing) {
                                            c.fillRect(8, 6, 5, 18); c.fillRect(17, 6, 5, 18)
                                        } else if (buttonIndex === 1) {
                                            c.beginPath(); c.moveTo(10, 5); c.lineTo(24, 15); c.lineTo(10, 25); c.closePath(); c.fill()
                                        } else {
                                            for (var i = 0; i < 2; ++i) {
                                                var x = 2 + i * 13
                                                c.beginPath()
                                                if (buttonIndex === 0) { c.moveTo(x + 13, 6); c.lineTo(x, 15); c.lineTo(x + 13, 24) }
                                                else { c.moveTo(x, 6); c.lineTo(x + 13, 15); c.lineTo(x, 24) }
                                                c.closePath(); c.fill()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
            }
            Button {
                id: repeatModeButton
                anchors.left: playback.right; anchors.leftMargin: 14; anchors.top: playback.top; anchors.topMargin: 6
                width: 48; height: 48; padding: 0
                property string mode: home.quran.repeat_mode || "stop"
                Accessible.name: mode === "track" ? "Repeat track" : (mode === "album" ? "Repeat album" : "Stop at last track")
                onClicked: host.request("quran_cycle_repeat_mode")
                background: Rectangle { radius: 9; color: repeatModeButton.down ? "#544a34" : "#101d33"; border.color: home.gold; border.width: 1.5 }
                contentItem: Item {
                    Canvas {
                        anchors.centerIn: parent; width: 36; height: 36
                        property string mode: repeatModeButton.mode
                        onModeChanged: requestPaint()
                        onPaint: {
                            var c = getContext("2d"); c.clearRect(0, 0, width, height)
                            var gold = c.createLinearGradient(0, 3, 0, 34)
                            gold.addColorStop(0, "#ffdc86"); gold.addColorStop(1, "#d79a2b")
                            c.strokeStyle = gold; c.fillStyle = gold; c.lineWidth = 3.2; c.lineCap = "round"; c.lineJoin = "round"
                            c.beginPath(); c.moveTo(5, 15); c.lineTo(5, 12); c.quadraticCurveTo(5, 7, 10, 7); c.lineTo(26, 7); c.stroke()
                            c.beginPath(); c.moveTo(23, 2); c.lineTo(30, 7); c.lineTo(23, 12); c.closePath(); c.fill()
                            c.beginPath(); c.moveTo(mode === "album" ? 26 : 17, 28); c.lineTo(9, 28); c.stroke()
                            c.beginPath(); c.moveTo(13, 23); c.lineTo(6, 28); c.lineTo(13, 33); c.closePath(); c.fill()
                            if (mode === "album") {
                                c.beginPath(); c.moveTo(26, 28); c.quadraticCurveTo(32, 28, 32, 23); c.lineTo(32, 18); c.stroke()
                                c.beginPath(); c.moveTo(12, 16); c.lineTo(18, 13); c.lineTo(24, 16); c.lineTo(18, 19); c.closePath(); c.fill()
                                c.lineWidth = 1.7
                                for (var i = 0; i < 2; i++) { var y = 19 + i * 3; c.beginPath(); c.moveTo(12, y); c.lineTo(18, y + 3); c.lineTo(24, y); c.stroke() }
                            } else if (mode === "track") {
                                c.beginPath(); c.arc(27, 27, 6.5, 0, Math.PI * 2); c.fill()
                                c.fillStyle = "#101d33"; c.font = "bold 10px sans-serif"; c.textAlign = "center"; c.textBaseline = "middle"; c.fillText("1", 27, 27)
                            } else {
                                c.fillRect(21, 21, 12, 12)
                            }
                        }
                    }
                }
            }
            RowLayout {
                id: progressRow
                anchors.left: coverDivider.right; anchors.leftMargin: 12; anchors.right: playbackDivider.left; anchors.rightMargin: 10
                anchors.bottom: parent.bottom; height: 18; spacing: 7
                Label { text: home.playbackTime(seekSlider.value); color: home.cream; font.pixelSize: 13 }
                Slider {
                    id: seekSlider
                    Layout.fillWidth: true; Layout.preferredHeight: 24
                    from: 0; to: Math.max(0, Number(home.quran.duration) || 0)
                    Component.onCompleted: value = Math.max(0, Math.min(to, Number(home.quran.position) || 0))
                    enabled: to > 0 && !!home.quran.track && !home.quran.interrupted
                    property string seekAlbum: ""
                    property string seekTrack: ""
                    property string pendingId: ""
                    property bool dragging: false
                    property bool pending: false
                    onPressedChanged: {
                        if (pressed) {
                            dragging = true
                            seekAlbum = home.quran.album || ""; seekTrack = home.quran.track || ""
                        } else if (seekTrack && seekAlbum === home.quran.album && seekTrack === home.quran.track) {
                            pending = true
                            pendingId = Date.now().toString() + "-" + Math.random().toString(36).slice(2)
                            dragging = false
                            seekTimeout.restart()
                            host.request("quran_seek", { album: seekAlbum, track: seekTrack, position: value, seek_id: pendingId })
                        } else dragging = false
                    }
                    background: Rectangle {
                        x: seekSlider.leftPadding; y: seekSlider.topPadding + seekSlider.availableHeight / 2 - height / 2
                        width: seekSlider.availableWidth; height: 5; radius: 3; color: "#617086"
                        Rectangle { width: parent.width * seekSlider.visualPosition; height: parent.height; radius: 3; color: home.gold }
                    }
                    handle: Rectangle {
                        x: seekSlider.leftPadding + seekSlider.visualPosition * (seekSlider.availableWidth - width)
                        y: seekSlider.topPadding + seekSlider.availableHeight / 2 - height / 2
                        width: 14; height: 22; radius: 7
                        gradient: Gradient { GradientStop { position: 0; color: "#ffe5a0" } GradientStop { position: 1; color: "#ffbd42" } }
                        border.color: "#dc9c2e"; border.width: 1
                    }
                }
                Label { text: home.playbackTime(home.quran.duration); color: home.cream; font.pixelSize: 13 }
            }
            Rectangle { id: playbackDivider; anchors.right: quranVolume.left; anchors.rightMargin: 15; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 75; color: home.gold }
            VolumeButton {
                id: quranVolume
                anchors.right: parent.right; anchors.rightMargin: 227; anchors.verticalCenter: parent.verticalCenter
                accessibleLabel: "Qur’an playback volume"
                level: host.audio.profiles && host.audio.profiles.quran !== undefined ? host.audio.profiles.quran : -1
                onRefreshRequested: host.request("volume_profiles_status")
                onSetLevel: host.request("volume_profile_set", { profile: "quran", value: value })
            }
            Rectangle {
                id: timerCapsule
                anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter
                width: 202; height: 57; radius: height / 2
                color: "#1a2636"
                border.color: "#ffc968"; border.width: 2
                Canvas {
                    id: timerPressHighlight
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Connections { target: timerSettings; function onDownChanged() { timerPressHighlight.requestPaint() } }
                    Connections { target: timerButton; function onDownChanged() { timerPressHighlight.requestPaint() } }
                    onPaint: {
                        var c = getContext("2d"), w = width, h = height, inset = 2, r = h / 2 - inset
                        c.clearRect(0, 0, w, h)
                        if (!timerSettings.down && !timerButton.down) return
                        c.save(); c.beginPath()
                        c.moveTo(inset + r, inset); c.lineTo(w - inset - r, inset)
                        c.quadraticCurveTo(w - inset, inset, w - inset, h / 2)
                        c.quadraticCurveTo(w - inset, h - inset, w - inset - r, h - inset)
                        c.lineTo(inset + r, h - inset)
                        c.quadraticCurveTo(inset, h - inset, inset, h / 2)
                        c.quadraticCurveTo(inset, inset, inset + r, inset)
                        c.closePath(); c.clip()
                        c.fillStyle = "rgba(91,74,48,0.5)"
                        if (timerSettings.down) c.fillRect(inset, inset, 56 - inset, h - 2 * inset)
                        if (timerButton.down) c.fillRect(57, inset, w - 57 - inset, h - 2 * inset)
                        c.restore()
                    }
                }
                Rectangle { x: 56; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 36; color: home.gold }
            }
            Button {
                id: timerButton
                anchors.right: timerCapsule.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter
                width: 145; height: 53
                property int secondsShown: home.quran.timer_active ? (home.quran.timer_remaining_seconds || 0) : (home.quran.timer_duration_seconds || 0)
                property string durationText: ("0" + Math.floor(secondsShown / 3600)).slice(-2) + ":" + ("0" + Math.floor(secondsShown / 60) % 60).slice(-2) + (home.quran.timer_active ? ":" + ("0" + secondsShown % 60).slice(-2) : "")
                onClicked: host.request(home.quran.timer_active ? "quran_timer_cancel" : "quran_timer_start")
                background: Item {}
                contentItem: Row {
                    spacing: 7
                    Item {
                        width: 31; height: parent.height
                        Canvas {
                            anchors.centerIn: parent; width: 26; height: 26
                            anchors.horizontalCenterOffset: -2
                            onPaint: {
                                var c = getContext("2d"); c.clearRect(0, 0, width, height)
                                c.strokeStyle = "#ffc968"; c.lineWidth = 2; c.lineCap = "round"; c.lineJoin = "round"
                                c.beginPath(); c.arc(13, 15, 9.5, 0, Math.PI * 2); c.stroke()
                                c.beginPath(); c.moveTo(13, 2); c.lineTo(13, 5.5); c.moveTo(10, 2); c.lineTo(16, 2); c.stroke()
                                c.beginPath(); c.moveTo(20, 6); c.lineTo(21.5, 4.5); c.stroke()
                                c.beginPath(); c.moveTo(13, 9); c.lineTo(13, 15); c.lineTo(18, 15); c.stroke()
                            }
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 0
                        transform: Translate { x: -7 }
                        Label { text: home.quran.timer_active ? "Stop timer" : "Start timer"; color: "#ffc34d"; font.bold: true; font.pixelSize: 16 }
                        Label { width: parent.width; text: timerButton.durationText; color: home.cream; font.pixelSize: 14; horizontalAlignment: Text.AlignHCenter }
                    }
                }
            }
            Button {
                id: timerSettings
                anchors.left: timerCapsule.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter
                width: 48; height: 48; padding: 0
                Accessible.name: "Timer settings"
                onClicked: host.openTimer()
                background: Item {}
                contentItem: Item {
                    Canvas {
                        anchors.centerIn: parent; width: 38; height: 38
                        onPaint: {
                            var c = getContext("2d"); c.clearRect(0,0,width,height); c.save(); c.scale(width / 32, height / 32); c.translate(16,16)
                            c.beginPath()
                            for (var i = 0; i < 8; ++i) {
                                var center = i * Math.PI / 4 - Math.PI / 2
                                var offsets = [-0.31, -0.18, 0.18, 0.31]
                                var radii = [10.5, 14, 14, 10.5]
                                for (var j = 0; j < offsets.length; ++j) {
                                    var a = center + offsets[j]; var r = radii[j]
                                    if (i === 0 && j === 0) c.moveTo(r * Math.cos(a), r * Math.sin(a))
                                    else c.lineTo(r * Math.cos(a), r * Math.sin(a))
                                }
                            }
                            c.closePath(); c.lineJoin = "round"; c.lineWidth = 2; c.strokeStyle = "#ffc968"; c.stroke()
                            c.beginPath(); c.arc(0,0,5.3,0,Math.PI*2); c.stroke(); c.restore()
                        }
                    }
                }
            }
        }
    }
}

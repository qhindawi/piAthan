import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts 1.12
import QtQuick.Window 2.12

ApplicationWindow {
    id: window
    visible: false
    width: 1024; height: 600
    color: "#081830"
    title: "piAthan"
    property var dashboardData: dashboard.data
    property var audio: window.dashboardData.audio || ({})
    property var quran: audio.quran || ({})
    property var library: audio.library || ({ albums: [] })
    property string volumeProfile: "athan"

    function request(action, args) { dashboard.command(action, args || {}) }
    readonly property var scheduleStatus: (dashboardData.status || {}).schedule || ({})
    readonly property bool scheduleFetchFailed: scheduleStatus.state === "retrying"
        || scheduleStatus.state === "failed" || scheduleStatus.state === "using_cached_times"
    readonly property string scheduleToken: scheduleStatus.request_token || ""
    property string requestedScheduleToken: ""
    readonly property bool scheduleRequestPending: !!scheduleToken && scheduleToken === requestedScheduleToken
    readonly property bool webFetchActive: scheduleStatus.state === "fetching" && !!scheduleStatus.fetch_started_ms
    readonly property bool scheduleRetryBusy: retryFeedback.running || scheduleRequestPending || webFetchActive
    readonly property bool scheduleFetchSucceeded: successFeedback.running && !scheduleRetryBusy
    property double displayedFetch: 0
    property bool fetchFeedbackInitialized: false
    readonly property string fetchEvent: (scheduleStatus.fetch_started_ms || 0) + "/" + (scheduleStatus.state || "")

    function updateFetchFeedback(initial) {
        var started = scheduleStatus.fetch_started_ms || 0
        if (!started) {
            successFeedback.stop()
            return
        }
        // Opening the dashboard hours later should not replay a cached result.
        if (initial && !webFetchActive && Date.now() - scheduleStatus.fetch_finished_ms > 2000) {
            displayedFetch = started
            return
        }
        if (started !== displayedFetch) {
            displayedFetch = started
            successFeedback.stop()
            if (!retryFeedback.running)
                retryFeedback.start()
        }
        if (scheduleStatus.state === "ready" && !retryFeedback.running)
            successFeedback.restart()
    }
    onFetchEventChanged: if (fetchFeedbackInitialized) updateFetchFeedback(false)
    Component.onCompleted: {
        fetchFeedbackInitialized = true
        updateFetchFeedback(true)
    }
    onScheduleTokenChanged: {
        if (scheduleToken && scheduleToken !== requestedScheduleToken)
            requestedScheduleToken = ""
    }
    function retrySchedule() {
        if (scheduleFetchFailed && scheduleToken && !scheduleRetryBusy
                && dashboard.requestScheduleRefresh(scheduleToken)) {
            requestedScheduleToken = scheduleToken
            retryFeedback.restart()
            requestAckTimer.restart()
        }
    }
    Timer {
        id: retryFeedback
        interval: 950
        onTriggered: {
            if (window.scheduleStatus.state === "ready" && window.scheduleStatus.fetch_started_ms === window.displayedFetch)
                successFeedback.restart()
        }
    }
    Timer { id: successFeedback; interval: 2000 }
    Timer {
        id: requestAckTimer
        interval: 5000
        onTriggered: if (window.scheduleRequestPending) window.requestedScheduleToken = ""
    }
    function openWeather() { weatherPopup.open() }
    function openTimer() { timerPopup.open() }
    function openQuran() { request("quran_library"); quranPopup.open() }
    function openVolume(profile) {
        volumeProfile = profile
        request("volume_profiles_status")
        prayerVolumePopup.open()
    }
    Timer {
        interval: 1000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: {
            request("quran_status")
        }
    }
    Timer {
        interval: 3000; repeat: true; running: quranPopup.visible; triggeredOnStart: true
        onTriggered: request("quran_library")
    }

    Rectangle {
        anchors.fill: parent; color: "#081830"
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 8
            HomeScreen { Layout.fillWidth: true; Layout.fillHeight: true; host: window }

        }
        Rectangle {
            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 16
            width: Math.min(380, parent.width - 32); height: errorMessage.implicitHeight + 20
            radius: 10; color: "#ed2a2734"; border.color: "#df9f88"; border.width: 1
            visible: errorMessage.text.length > 0; z: 100
            Label { id: errorMessage; anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; anchors.margins: 10; text: audio.ok === false ? (audio.error || "") : ""; color: "#fff0e4"; font.pixelSize: 14; wrapMode: Text.Wrap }
        }
    }
    WeatherPopup { id: weatherPopup; weather: window.dashboardData.weather || ({}); bridge: dashboard }
    TimerPopup { id: timerPopup; host: window; quran: window.quran }
    QuranPopup { id: quranPopup; host: window; bridge: dashboard; library: window.library; quran: window.quran; preview: window.dashboardData.album_preview || ({}) }
    Popup {
        id: prayerVolumePopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 32); height: 210
        padding: 22
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        Overlay.modal: Rectangle { color: "#60030a14" }
        background: Rectangle {
            radius: 16
            color: "#b3142238"
            border.color: "#b9d1ad6a"
            border.width: 1
            GlossSheen {}
        }
        contentItem: ColumnLayout {
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Label { text: volumeProfile === "athan" ? "Athan volume" : "Qur'an playback volume"; color: "#fff0d6"; font.pixelSize: 22; font.bold: true; Layout.fillWidth: true }
                Button {
                    id: closePrayerVolume
                    Layout.preferredWidth: 48; Layout.preferredHeight: 48
                    text: "×"
                    Accessible.name: "Close volume"
                    onClicked: prayerVolumePopup.close()
                    background: Rectangle { color: closePrayerVolume.down ? "#59485970" : "transparent"; radius: 8 }
                    contentItem: Text { text: closePrayerVolume.text; color: "#fff0d6"; font.pixelSize: 32; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#d2ac61" }
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 14
                Button {
                    id: prayerVolumeDown
                    Layout.preferredWidth: 68; Layout.preferredHeight: 68
                    text: "−"
                    Accessible.name: "Decrease volume"
                    onClicked: request("volume_profile_step", { profile: volumeProfile, delta: -0.05 })
                    background: Rectangle { radius: 12; color: prayerVolumeDown.down ? "#b36b7c8e" : "#805a687c"; border.color: "#806f8090" }
                    contentItem: Text { text: prayerVolumeDown.text; color: "#fff0d6"; font.pixelSize: 36; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: audio.profiles && audio.profiles[volumeProfile] !== undefined ? Math.round(audio.profiles[volumeProfile] * 100) + "%" : "--"
                    color: "#fff0d6"; font.pixelSize: 42
                }
                Button {
                    id: prayerVolumeUp
                    Layout.preferredWidth: 68; Layout.preferredHeight: 68
                    text: "+"
                    Accessible.name: "Increase volume"
                    onClicked: request("volume_profile_step", { profile: volumeProfile, delta: 0.05 })
                    background: Rectangle { radius: 12; color: prayerVolumeUp.down ? "#b36b7c8e" : "#805a687c"; border.color: "#806f8090" }
                    contentItem: Text { text: prayerVolumeUp.text; color: "#fff0d6"; font.pixelSize: 36; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
            }
        }
    }
}

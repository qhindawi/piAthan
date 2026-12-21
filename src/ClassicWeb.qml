import QtQuick 2.12
import QtWebEngine 1.7
import QtWebChannel 1.0

WebEngineView {
    id: view
    property var host
    property bool online: false
    url: Qt.resolvedUrl("classic_web/index.html")
    backgroundColor: "#081830"
    settings.localContentCanAccessRemoteUrls: false
    onNavigationRequested: {
        if (request.url.toString() !== Qt.resolvedUrl("classic_web/index.html").toString())
            request.action = WebEngineNavigationRequest.IgnoreRequest
    }
    onLoadingChanged: if (loadRequest.status === WebEngineLoadRequest.LoadFailedStatus) online = false
    onRenderProcessTerminated: online = false
    webChannel: WebChannel {
        registeredObjects: [api]
    }
    QtObject {
        id: api
        WebChannel.id: "classic"
        readonly property string snapshot: JSON.stringify({
            clock: host.dashboardData.clock, date: host.dashboardData.date, sunrise: host.dashboardData.sunrise,
            hijri: (host.dashboardData.schedule || {}).hijri, mosque: (host.dashboardData.schedule || {}).mosque_name,
            rows: host.dashboardData.rows, next: host.dashboardData.nextName, duha: host.dashboardData.showDuha,
            countdown: host.dashboardData.countdown, current: (host.dashboardData.weather || {}).current,
            location: (host.dashboardData.weather || {}).location, weather: host.dashboardData.weather,
            library: host.library, player: host.quran, profiles: host.audio.profiles,
            status: host.scheduleStatus, busy: host.scheduleRetryBusy, success: host.scheduleFetchSucceeded,
            retry: host.scheduleFetchFailed, pending: host.scheduleRequestPending
        })
        function ready() { view.online = true }
        function back() { dashboard.backTapped() }
        function play() { dashboard.togglePlayback() }
        function next() { dashboard.nextTrack() }
        function repeatMode() { dashboard.cycleRepeat() }
        function timer() { dashboard.toggleSleepTimer() }
        function duration() { view.runJavaScript("openPopup('timer')") }
        function library() { view.runJavaScript("openPopup('quran')"); host.request("quran_library") }
        function weather() { view.runJavaScript("openPopup('weather')") }
        function retry() { host.retrySchedule() }
        function volume(profile, percent) {
            if ((profile === "athan" || profile === "quran") && isFinite(percent))
                host.request("volume_profile_set", {profile: profile, value: Math.max(0, Math.min(100, percent)) / 100})
        }
        function seek(album, track, position, token) {
            if (album === host.quran.album && track === host.quran.track && !host.quran.interrupted)
                host.request("quran_seek", {album: album, track: track, position: position, seek_id: token})
        }
        function selectTrack(album, index) { host.request("quran_select", {album: album, track: index}) }
        function refreshLibrary() { host.request("quran_library", {refresh: true}) }
        function setTimer(hours, minutes) { host.request("quran_timer_set", {hours: hours, minutes: minutes}) }
        function resetTimer() { host.request("quran_timer_reset") }
        function refreshWeather() { host.requestWeatherRefresh() }
    }
}

import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts 1.12

Popup {
    id: popup
    property var host
    property var bridge
    property var library: ({ albums: [] })
    property var quran: ({})
    property var preview: ({})
    property string selectedFolder: ""
    property string previewRequested: ""
    readonly property var albums: library.albums || []
    readonly property bool scanning: !!quran.library_scanning || !!library.scanning
    readonly property var selectedAlbum: {
        for (var i = 0; i < albums.length; ++i)
            if (albums[i].folder === selectedFolder) return albums[i]
        return null
    }
    readonly property var tracks: selectedAlbum ? selectedAlbum.tracks : []
    readonly property string previewPath: preview.album === selectedFolder && preview.artwork ? preview.artwork : (selectedFolder === quran.album && quran.artwork ? quran.artwork : "")
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(parent.width * 0.68, 700); height: Math.min(parent.height * 0.72, 430)
    padding: 20; modal: true; focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    Overlay.modal: Rectangle { color: "#60030a14" }
    background: Rectangle {
        radius: 16; border.color: "#d8b46c"; border.width: 1
        gradient: Gradient { GradientStop { position: 0; color: "#9e344c63" } GradientStop { position: 1; color: "#b30b1c31" } }
        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"), w = width, h = height, r = 16
                c.clearRect(0, 0, w, h); c.save()
                c.beginPath(); c.moveTo(r, 1); c.lineTo(w - r, 1); c.quadraticCurveTo(w - 1, 1, w - 1, r)
                c.lineTo(w - 1, h - r); c.quadraticCurveTo(w - 1, h - 1, w - r, h - 1)
                c.lineTo(r, h - 1); c.quadraticCurveTo(1, h - 1, 1, h - r)
                c.lineTo(1, r); c.quadraticCurveTo(1, 1, r, 1); c.closePath(); c.clip()
                var sheen = c.createLinearGradient(0, 0, w * 0.6, h * 0.65)
                sheen.addColorStop(0, "rgba(255,255,255,0.16)")
                sheen.addColorStop(1, "rgba(255,255,255,0.01)")
                c.fillStyle = sheen; c.beginPath(); c.moveTo(0, 0); c.lineTo(w * 0.48, 0)
                c.lineTo(w * 0.05, h); c.lineTo(0, h); c.closePath(); c.fill()
                var edge = c.createLinearGradient(0, 0, 0, 30)
                edge.addColorStop(0, "rgba(255,255,255,0.20)"); edge.addColorStop(1, "rgba(255,255,255,0)")
                c.fillStyle = edge; c.fillRect(0, 1, w, 30); c.restore()
            }
        }
    }
    function findFolder(name) {
        for (var i = 0; i < albums.length; ++i) if (albums[i].folder === name) return i
        return -1
    }
    function findTrack() {
        if (selectedFolder !== quran.album) return -1
        for (var i = 0; i < tracks.length; ++i) if (tracks[i].file === quran.track) return i
        return -1
    }
    function syncFolder() {
        if (findFolder(selectedFolder) < 0) {
            selectedFolder = findFolder(quran.album) >= 0 ? quran.album : ""
        }
        if (selectedFolder && previewRequested !== selectedFolder) {
            previewRequested = selectedFolder
            bridge.previewAlbumArtwork(selectedFolder)
        }
    }
    onOpened: { selectedFolder = quran.album || ""; previewRequested = ""; syncFolder() }
    onLibraryChanged: if (visible) syncFolder()
    onQuranChanged: if (visible && !selectedFolder && quran.album) syncFolder()

    contentItem: ColumnLayout {
        spacing: 10
        Item {
            Layout.fillWidth: true; Layout.preferredHeight: 44
            Label { anchors.centerIn: parent; text: "Qur’an player"; color: "#fff4e3"; font.pixelSize: 24; font.bold: true }
            Button {
                id: closeQuran
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 48; height: 48; text: "×"
                Accessible.name: "Close Qur’an player"
                onClicked: popup.close()
                background: Rectangle { color: closeQuran.down ? "#59485970" : "transparent"; radius: 8 }
                contentItem: Text { text: closeQuran.text; color: "#fff0d6"; font.pixelSize: 32; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            }
        }
        RowLayout {
            id: quranContentRow
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 22
            transform: Translate { y: -24 }
            Rectangle {
                Layout.preferredWidth: Math.min(210, parent.height); Layout.preferredHeight: width
                Layout.alignment: Qt.AlignTop
                radius: 10; color: "#172b42"; border.color: "#d8b46c"; border.width: 1; clip: true
                Image { anchors.fill: parent; anchors.margins: 4; source: popup.previewPath ? "file://" + popup.previewPath : ""; fillMode: Image.PreserveAspectFit; asynchronous: true }
                Label { anchors.centerIn: parent; visible: !popup.previewPath; text: "Qur’an"; color: "#f1c66e"; font.pixelSize: 24 }
            }
            ColumnLayout {
                id: selectorColumn
                Layout.fillWidth: true; Layout.alignment: Qt.AlignTop; spacing: 6
                Label { text: "Folder"; color: "#fff4e3"; font.pixelSize: 17; font.bold: true }
                LibraryDropdown {
                    Layout.fillWidth: true; textRole: "folder"; model: popup.albums
                    boundaryItem: popup.background
                    emptyText: popup.scanning ? "Audios are being scanned" : "Choose a folder"; currentIndex: popup.findFolder(popup.selectedFolder)
                    onActivated: { popup.selectedFolder = popup.albums[index].folder; popup.syncFolder() }
                }
                Label { text: "Track"; color: "#fff4e3"; font.pixelSize: 17; font.bold: true; Layout.topMargin: 8 }
                LibraryDropdown {
                    Layout.fillWidth: true; textRole: "title"; model: popup.tracks
                    boundaryItem: popup.background
                    enabled: popup.tracks.length > 0; emptyText: popup.scanning ? "Audios are being scanned" : "Choose a track"; currentIndex: popup.findTrack()
                    onActivated: host.request("quran_select", { album: popup.selectedFolder, track: index })
                }
                Label { visible: !!popup.library.error; text: popup.library.error || ""; color: "#ffb2a7"; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap }
                Label { visible: popup.scanning && popup.albums.length > 0; text: "Checking for audio updates…"; color: "#ffc968"; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap }
                Label { visible: !!popup.library.scan_error && !popup.library.error; text: popup.library.scan_error || ""; color: "#ffb2a7"; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap }
                Label { visible: host.audio.ok === false; text: host.audio.error || ""; color: "#ffb2a7"; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap }
            }
        }
        DashboardButton {
            text: "↻  Refresh"; Layout.alignment: Qt.AlignHCenter
            onClicked: { popup.previewRequested = ""; host.request("quran_library", { refresh: true }) }
        }
    }
}

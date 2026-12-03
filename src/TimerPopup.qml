import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts 1.12

Popup {
    id: popup
    property var host
    property var quran: ({})
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(560, parent.width - 32); height: 310
    padding: 18; modal: true; focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    Overlay.modal: Rectangle { color: "#60030a14" }
    background: Rectangle { radius: 16; color: "#b3142238"; border.color: "#b9d1ad6a"; border.width: 1; GlossSheen {} }
    onOpened: {
        var duration = quran.timer_duration_seconds || 0
        hours.currentIndex = Math.floor(duration / 3600)
        minutes.currentIndex = Math.floor(duration / 60) % 60
    }
    contentItem: ColumnLayout {
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Label { text: "Timer duration"; color: "#fff4e3"; font.pixelSize: 23; font.bold: true; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
            Button {
                id: closeTimer
                Layout.preferredWidth: 44; Layout.preferredHeight: 44; text: "×"
                Accessible.name: "Close timer settings"
                onClicked: popup.close()
                background: Rectangle { radius: 8; color: closeTimer.down ? "#59485970" : "transparent" }
                contentItem: Text { text: closeTimer.text; color: "#fff0d6"; font.pixelSize: 32; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true
            radius: 12; color: "transparent"; border.color: "#d7ac55"; border.width: 1
            RowLayout {
                anchors.centerIn: parent; spacing: 12
                Label { text: "Hours"; color: "#fff4e3"; font.pixelSize: 17 }
                TimerWheel { id: hours; count: 24; Layout.preferredWidth: 84; Layout.preferredHeight: 126 }
                Item { Layout.preferredWidth: 12 }
                Label { text: "Minutes"; color: "#fff4e3"; font.pixelSize: 17 }
                TimerWheel { id: minutes; count: 60; Layout.preferredWidth: 84; Layout.preferredHeight: 126 }
            }
        }
        Label { visible: !!quran.timer_active; text: "A running timer keeps its current end time until stopped."; color: "#e4d3b5"; font.pixelSize: 12; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
        Label { visible: host.audio.ok === false; text: host.audio.error || ""; color: "#ffb2a7"; font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideRight }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter; spacing: 20
            DashboardButton { text: "Reset"; onClicked: { hours.currentIndex = 0; minutes.currentIndex = 0; host.request("quran_timer_reset") } }
            DashboardButton { text: "Save"; onClicked: { host.request("quran_timer_set", { hours: hours.currentIndex, minutes: minutes.currentIndex }); popup.close() } }
        }
    }
}

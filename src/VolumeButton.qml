import QtQuick 2.12
import QtQuick.Controls 2.12

Button {
    id: control
    width: 48; height: 48
    property string accessibleLabel: "Volume"
    property real level: -1
    signal setLevel(real value)
    signal refreshRequested()
    readonly property int percent: level < 0 ? -1 : Math.round(level * 100)
    readonly property int shownPercent: slider.pressed ? Math.round(slider.value) : percent
    readonly property int waves: shownPercent <= 0 ? 0 : Math.ceil(shownPercent * 3 / 100)
    Accessible.name: accessibleLabel + (shownPercent >= 0 ? " " + shownPercent + "%" : "")
    onClicked: {
        if (panel.visible) {
            panel.close()
        } else {
            refreshRequested()
            panel.open()
        }
    }
    background: Rectangle {
        color: control.down ? "#263752" : "#101d33"
        radius: width / 2; border.color: "#ffc34d"; border.width: 2
    }
    contentItem: Item {
        Canvas {
            id: speaker
            anchors.centerIn: parent; width: 29; height: 27
            property int waveCount: control.waves
            property bool muted: control.shownPercent === 0
            onWaveCountChanged: requestPaint()
            onMutedChanged: requestPaint()
            onPaint: {
                var c = getContext("2d")
                c.clearRect(0, 0, width, height)
                c.fillStyle = "#fff4e3"; c.strokeStyle = "#fff4e3"
                c.lineWidth = 2; c.lineCap = "round"
                c.beginPath(); c.moveTo(2, 10); c.lineTo(7, 10); c.lineTo(13, 5)
                c.lineTo(13, 22); c.lineTo(7, 17); c.lineTo(2, 17); c.closePath(); c.fill()
                if (muted) {
                    c.beginPath(); c.moveTo(18, 10); c.lineTo(24, 16)
                    c.moveTo(24, 10); c.lineTo(18, 16); c.stroke()
                }
                for (var i = 0; i < waveCount; i++) {
                    c.beginPath(); c.arc(13, 13.5, 5 + 4.5 * i, -0.75, 0.75); c.stroke()
                }
            }
        }
    }

    Popup {
        id: panel
        parent: control
        x: (control.width - width) / 2; y: -height - 6
        width: 60; height: 166; padding: 6
        modal: false; dim: false; focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        onOpened: { slider.forceActiveFocus(); dismiss.restart() }
        onClosed: { dismiss.stop(); slider.commit() }
        background: Rectangle {
            radius: 16; color: "#b3142238"; border.color: "#b9d1ad6a"
            GlossSheen {}
        }
        contentItem: Item {
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: control.shownPercent >= 0 ? control.shownPercent + "%" : "—"
                color: "#fff4e3"; font.pixelSize: 15; font.bold: true
            }
            Slider {
                id: slider
                anchors.fill: parent; anchors.topMargin: 22
                orientation: Qt.Vertical; from: 0; to: 100; stepSize: 1
                snapMode: Slider.SnapAlways; padding: 4; live: true
                enabled: control.percent >= 0
                Accessible.name: control.accessibleLabel
                property int pendingPercent: -1
                Binding {
                    target: slider; property: "value"
                    value: Math.max(0, control.percent)
                    when: !slider.pressed && slider.pendingPercent < 0
                }
                function commit() {
                    sendDelay.stop()
                    if (pendingPercent >= 0) {
                        var next = pendingPercent
                        if (next !== control.percent)
                            control.setLevel(next / 100)
                        pendingPercent = -1
                    }
                }
                onMoved: {
                    pendingPercent = Math.round(value)
                    if (!sendDelay.running) sendDelay.start()
                    if (!pressed) dismiss.restart()
                }
                onPressedChanged: {
                    if (pressed) dismiss.stop()
                    else if (panel.visible) { commit(); dismiss.restart() }
                }
                background: Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: slider.topPadding + knob.height / 2
                    height: slider.availableHeight - knob.height
                    width: 5; radius: width / 2; color: "#526076"
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width; height: parent.height * slider.position
                        radius: parent.radius; color: "#ffc34d"
                    }
                }
                handle: Rectangle {
                    id: knob
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: slider.topPadding + slider.visualPosition * (slider.availableHeight - height)
                    width: 18; height: 18; radius: 9
                    color: slider.pressed ? "#ffe09a" : "#ffc34d"; border.color: "#ffd986"
                }
                Timer { id: sendDelay; interval: 150; onTriggered: slider.commit() }
            }
        }
        Timer { id: dismiss; interval: 3000; onTriggered: if (!slider.pressed) panel.close() }
    }
}

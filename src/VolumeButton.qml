import QtQuick 2.12
import QtQuick.Controls 2.12

Button {
    id: control
    width: 48; height: 48
    property string accessibleLabel: "Volume"
    Accessible.name: accessibleLabel
    background: Rectangle {
        color: control.down ? "#263752" : "#101d33"
        radius: width / 2; border.color: "#ffc34d"; border.width: 2
    }
    contentItem: Item {
        Canvas {
            anchors.centerIn: parent; width: 27; height: 27
            onPaint: {
                var c = getContext("2d")
                c.clearRect(0, 0, width, height); c.fillStyle = "#fff4e3"; c.strokeStyle = "#fff4e3"; c.lineWidth = 2; c.lineCap = "round"
                c.beginPath(); c.moveTo(3, 10); c.lineTo(8, 10); c.lineTo(14, 5); c.lineTo(14, 22); c.lineTo(8, 17); c.lineTo(3, 17); c.closePath(); c.fill()
                c.beginPath(); c.arc(15, 13.5, 5, -0.75, 0.75); c.stroke()
                c.beginPath(); c.arc(15, 13.5, 9, -0.75, 0.75); c.stroke()
            }
        }
    }
}

import QtQuick 2.12
import QtQuick.Controls 2.12

Item {
    id: wheel
    property int count: 60
    property alias currentIndex: tumbler.currentIndex
    implicitWidth: 84; implicitHeight: 126
    Rectangle { anchors.fill: parent; radius: 14; color: "#99121f35"; border.color: "#efc25c"; border.width: 2 }
    Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        anchors.margins: 2; height: parent.height / 3; radius: 10
        gradient: Gradient { GradientStop { position: 0; color: "#c2ffcd6c" } GradientStop { position: 1; color: "#c286561d" } }
        border.color: "#dcb462"
    }
    Tumbler {
        id: tumbler
        anchors.fill: parent; model: wheel.count; visibleItemCount: 3; wrap: true
        background: Item {}
        delegate: Text {
            text: ("0" + modelData).slice(-2)
            color: "#fff4e3"; font.pixelSize: 24; font.bold: true
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            opacity: Math.abs(Tumbler.displacement) < 0.5 ? 1 : 0.45
        }
    }
}

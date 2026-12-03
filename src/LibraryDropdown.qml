import QtQuick 2.12
import QtQuick.Controls 2.12

ComboBox {
    id: control
    property string emptyText: "Select"
    property Item boundaryItem: null
    implicitHeight: 44
    implicitWidth: 250
    textRole: "title"
    displayText: currentIndex < 0 ? emptyText : currentText
    padding: 8
    leftPadding: 16
    rightPadding: 42
    contentItem: Text {
        text: control.displayText; color: "#fff4e3"; font.pixelSize: 18
        verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
    }
    indicator: Canvas {
        x: control.width - width - 14; y: (control.height - height) / 2
        width: 18; height: 12
        onPaint: {
            var c = getContext("2d"); c.clearRect(0,0,width,height)
            c.strokeStyle = "#ffd176"; c.lineWidth = 2.5; c.lineCap = "round"; c.lineJoin = "round"
            c.beginPath(); c.moveTo(2, 3); c.lineTo(9, 10); c.lineTo(16, 3); c.stroke()
        }
    }
    background: Canvas {
        id: fieldBackground
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections { target: control.popup; function onVisibleChanged() { fieldBackground.requestPaint() } }
        onPaint: {
            var c = getContext("2d"), w = width, h = height, r = 10
            var open = control.popup && control.popup.visible
            c.clearRect(0, 0, w, h)
            var g = c.createLinearGradient(0, 0, 0, h)
            g.addColorStop(0, "rgba(43,70,98,0.93)"); g.addColorStop(1, "rgba(13,33,56,0.94)")
            c.beginPath(); c.moveTo(0.5, h - (open ? 0 : r))
            c.lineTo(0.5, r); c.quadraticCurveTo(0.5, 0.5, r, 0.5)
            c.lineTo(w - r, 0.5); c.quadraticCurveTo(w - 0.5, 0.5, w - 0.5, r)
            c.lineTo(w - 0.5, h - (open ? 0 : r))
            if (!open) { c.quadraticCurveTo(w - 0.5, h - 0.5, w - r, h - 0.5); c.lineTo(r, h - 0.5); c.quadraticCurveTo(0.5, h - 0.5, 0.5, h - r) }
            c.closePath(); c.fillStyle = g; c.fill()
            c.beginPath(); c.moveTo(0.5, h - (open ? 0 : r)); c.lineTo(0.5, r)
            c.quadraticCurveTo(0.5, 0.5, r, 0.5); c.lineTo(w - r, 0.5)
            c.quadraticCurveTo(w - 0.5, 0.5, w - 0.5, r); c.lineTo(w - 0.5, h - (open ? 0 : r))
            if (!open) { c.quadraticCurveTo(w - 0.5, h - 0.5, w - r, h - 0.5); c.lineTo(r, h - 0.5); c.quadraticCurveTo(0.5, h - 0.5, 0.5, h - r) }
            c.strokeStyle = "#d8b46c"; c.lineWidth = 1; c.stroke()
        }
    }
    delegate: ItemDelegate {
        width: control.width - 2; height: 40
        text: modelData && modelData[control.textRole] !== undefined ? modelData[control.textRole] : ""
        highlighted: control.highlightedIndex === index
        contentItem: Text { text: parent.text; color: "#fff4e3"; font.pixelSize: 17; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; leftPadding: 12 }
        background: Rectangle { color: parent.highlighted ? "#9b79502a" : "transparent" }
    }
    popup: Popup {
        property real maxListHeight: 194
        x: 0; y: control.height - 1; width: control.width
        implicitHeight: Math.max(0, Math.min(contentItem.implicitHeight + 2, maxListHeight))
        onAboutToShow: {
            if (control.boundaryItem) {
                var bottom = control.mapToItem(control.boundaryItem, 0, control.height).y
                maxListHeight = Math.max(0, control.boundaryItem.height - bottom - 2)
            } else {
                maxListHeight = 194
            }
        }
        padding: 1
        contentItem: ListView {
            clip: true; implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        background: Canvas {
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"), w = width, h = height, r = 10
                c.clearRect(0, 0, w, h); c.fillStyle = "rgba(13,33,56,0.94)"
                c.beginPath(); c.moveTo(0.5, 0); c.lineTo(0.5, h - r)
                c.quadraticCurveTo(0.5, h - 0.5, r, h - 0.5); c.lineTo(w - r, h - 0.5)
                c.quadraticCurveTo(w - 0.5, h - 0.5, w - 0.5, h - r); c.lineTo(w - 0.5, 0)
                c.closePath(); c.fill()
                c.beginPath(); c.moveTo(0.5, 0); c.lineTo(0.5, h - r)
                c.quadraticCurveTo(0.5, h - 0.5, r, h - 0.5); c.lineTo(w - r, h - 0.5)
                c.quadraticCurveTo(w - 0.5, h - 0.5, w - 0.5, h - r); c.lineTo(w - 0.5, 0)
                c.strokeStyle = "#d8b46c"; c.lineWidth = 1; c.stroke()
            }
        }
    }
}

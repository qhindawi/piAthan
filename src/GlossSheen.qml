import QtQuick 2.12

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

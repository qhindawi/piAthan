import QtQuick 2.12

Canvas {
    id: icon
    property var weatherCode: null
    property bool layeredClouds: false
    implicitWidth: 76
    implicitHeight: 65
    onWeatherCodeChanged: requestPaint()
    onLayeredCloudsChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var c = getContext("2d")
        c.clearRect(0, 0, width, height)
        c.save(); c.scale(width / 100, height / 80)
        var code = weatherCode
        var clear = code === 0
        var partly = code === 1 || code === 2
        var cloudy = code === 3
        var fog = code === 45 || code === 48
        var drizzle = [51, 53, 55, 56, 57].indexOf(code) !== -1
        var rain = [61, 63, 65, 66, 67, 80, 81, 82].indexOf(code) !== -1
        var snow = [71, 73, 75, 77, 85, 86].indexOf(code) !== -1
        var storm = [95, 96, 97, 99].indexOf(code) !== -1
        c.lineCap = "round"; c.lineJoin = "round"
        function sun(x, y, radius) {
            c.strokeStyle = "#ffd277"; c.lineWidth = 3
            for (var i = 0; i < 8; i++) {
                var a = i * Math.PI / 4
                c.beginPath(); c.moveTo(x + Math.cos(a) * (radius + 4), y + Math.sin(a) * (radius + 4))
                c.lineTo(x + Math.cos(a) * (radius + 9), y + Math.sin(a) * (radius + 9)); c.stroke()
            }
            var g = c.createLinearGradient(0, y - radius, 0, y + radius)
            g.addColorStop(0, "#fff0af"); g.addColorStop(1, "#f5a928")
            c.fillStyle = g; c.beginPath(); c.arc(x, y, radius, 0, Math.PI * 2); c.fill()
        }
        function cloud() {
            var g = c.createLinearGradient(0, 17, 0, 56)
            g.addColorStop(0, "#fff9e9"); g.addColorStop(0.55, "#e8e8e8"); g.addColorStop(1, "#a7aeb7")
            c.fillStyle = g; c.strokeStyle = "#e2bf7b"; c.lineWidth = 1
            c.beginPath(); c.moveTo(20, 54)
            c.bezierCurveTo(8, 54, 7, 37, 22, 34)
            c.bezierCurveTo(22, 23, 35, 18, 44, 24)
            c.bezierCurveTo(51, 9, 72, 12, 76, 29)
            c.bezierCurveTo(92, 26, 98, 53, 81, 54)
            c.closePath(); c.fill(); c.stroke()
        }
        function drop(x, y, size) {
            c.fillStyle = "#a6d0ed"; c.beginPath(); c.moveTo(x, y - size)
            c.bezierCurveTo(x - size, y, x - size, y + size, x, y + size)
            c.bezierCurveTo(x + size, y + size, x + size, y, x, y - size); c.fill()
        }
        if (clear) sun(50, 37, 18)
        else if (partly || cloudy || fog || drizzle || rain || snow || storm) {
            if (partly) sun(32, 25, 13)
            cloud()
            if (layeredClouds) { c.save(); c.translate(33, 18); c.scale(0.65, 0.65); cloud(); c.restore() }
            if (rain || drizzle || storm) {
                var size = drizzle ? 2 : 3.2
                var y = 66
                for (var d = 0; d < 4; d++) drop(28 + d * 14, y, size)
            }
            if (fog) {
                c.strokeStyle = "#c5ced5"; c.lineWidth = 3
                c.beginPath(); c.moveTo(22, 62); c.lineTo(78, 62); c.moveTo(29, 69); c.lineTo(71, 69); c.stroke()
            }
            if (snow) {
                c.strokeStyle = "#c1e3ff"; c.lineWidth = 2
                for (var n = 0; n < 3; n++) {
                    var x = 33 + n * 17
                    for (var j = 0; j < 3; j++) {
                        var angle = j * Math.PI / 3
                        c.beginPath(); c.moveTo(x - 5 * Math.cos(angle), 66 - 5 * Math.sin(angle))
                        c.lineTo(x + 5 * Math.cos(angle), 66 + 5 * Math.sin(angle)); c.stroke()
                    }
                }
            }
            if (storm) {
                c.fillStyle = "#ffc34d"; c.beginPath(); c.moveTo(51, 48); c.lineTo(41, 65)
                c.lineTo(49, 65); c.lineTo(44, 78); c.lineTo(63, 58); c.lineTo(54, 58); c.lineTo(59, 48); c.closePath(); c.fill()
            }
        } else {
            c.fillStyle = "#fff4e3"; c.font = "bold 48px sans-serif"; c.textAlign = "center"; c.fillText("?", 50, 55)
        }
        c.restore()
    }
}

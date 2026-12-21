function drawDate(c, width, height, kind) {
    c.clearRect(0, 0, width, height)
    c.save(); c.scale(width / 32, height / 32)
    c.fillStyle = "#ffc34d"; c.strokeStyle = "#ffc34d"; c.lineWidth = 2.4; c.lineCap = "round"; c.lineJoin = "round"
    if (kind === "hijri") {
        c.beginPath(); c.moveTo(16, 3); c.bezierCurveTo(1, 6, 2, 28, 17, 29)
        c.bezierCurveTo(23, 29, 27, 26, 29, 22); c.bezierCurveTo(18, 25, 9, 15, 16, 3); c.closePath(); c.fill()
        c.beginPath()
        for (var i = 0; i < 10; ++i) {
            var angle = -Math.PI / 2 + i * Math.PI / 5
            var radius = i % 2 === 0 ? 4 : 1.6
            if (i === 0) c.moveTo(25 + radius * Math.cos(angle), 8 + radius * Math.sin(angle))
            else c.lineTo(25 + radius * Math.cos(angle), 8 + radius * Math.sin(angle))
        }
        c.closePath(); c.fill()
    } else if (kind === "sunrise") {
        c.beginPath(); c.arc(10, 23, 6, Math.PI, 2 * Math.PI); c.fill()
        c.beginPath(); c.moveTo(1.5, 25); c.lineTo(19, 25)
        c.moveTo(10, 12); c.lineTo(10, 14)
        c.moveTo(2, 15); c.lineTo(4, 17)
        c.moveTo(18, 15); c.lineTo(16, 17); c.stroke()
        c.beginPath(); c.moveTo(25, 22); c.lineTo(25, 8)
        c.moveTo(21, 12); c.lineTo(25, 8); c.lineTo(29, 12); c.stroke()
    } else {
        c.beginPath(); c.moveTo(7, 8); c.lineTo(25, 8); c.quadraticCurveTo(28, 8, 28, 11)
        c.lineTo(28, 26); c.quadraticCurveTo(28, 29, 25, 29); c.lineTo(7, 29)
        c.quadraticCurveTo(4, 29, 4, 26); c.lineTo(4, 11); c.quadraticCurveTo(4, 8, 7, 8); c.closePath(); c.stroke()
        c.fillRect(5, 10, 22, 4)
        c.beginPath(); c.moveTo(10, 4); c.lineTo(10, 10); c.moveTo(22, 4); c.lineTo(22, 10); c.stroke()
    }
    c.restore()
}

function drawWeather(c, width, height, weatherCode, layeredClouds) {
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

function drawPrayer(ctx, width, height, prayer) {
    ctx.clearRect(0, 0, width, height)
    ctx.save()
    ctx.scale(width / 40, height / 40)
    ctx.lineWidth = 2
    ctx.lineCap = "round"
    ctx.strokeStyle = "#ffc34d"
    ctx.fillStyle = "#ffc34d"
    if (prayer === "Fajr") {
        // A crescent above the first glow of dawn; the sun is still below the horizon.
        var glow = ctx.createRadialGradient(20, 29, 0, 20, 29, 15)
        glow.addColorStop(0, "rgba(255, 195, 77, 0.65)")
        glow.addColorStop(1, "rgba(255, 195, 77, 0)")
        ctx.fillStyle = glow
        ctx.fillRect(4, 14, 32, 18)
        ctx.fillStyle = "#ffc34d"
        ctx.beginPath(); ctx.moveTo(5, 32); ctx.quadraticCurveTo(20, 24, 35, 32)
        ctx.quadraticCurveTo(20, 29, 5, 32); ctx.closePath(); ctx.fill()
        ctx.beginPath(); ctx.moveTo(20, 4); ctx.bezierCurveTo(10, 7, 12, 20, 21, 21)
        ctx.bezierCurveTo(25, 21, 28, 19, 29, 16)
        ctx.bezierCurveTo(22, 18, 16, 12, 20, 4); ctx.closePath(); ctx.fill()
    } else if (prayer === "Isha") {
        ctx.beginPath()
        ctx.moveTo(20, 4)
        ctx.bezierCurveTo(2, 8, 4, 34, 21, 35)
        ctx.bezierCurveTo(27, 35, 32, 32, 34, 27)
        ctx.bezierCurveTo(21, 30, 11, 18, 20, 4)
        ctx.closePath()
        ctx.fill()
        function star(x, y, radius) {
            ctx.beginPath()
            for (var p = 0; p < 8; ++p) {
                var a = -Math.PI / 2 + p * Math.PI / 4
                var r = p % 2 === 0 ? radius : radius * 0.35
                if (p === 0) ctx.moveTo(x + r * Math.cos(a), y + r * Math.sin(a))
                else ctx.lineTo(x + r * Math.cos(a), y + r * Math.sin(a))
            }
            ctx.closePath(); ctx.fill()
        }
        star(29, 9, 3)
        star(24, 16, 2)
        star(33, 18, 1.6)
    } else if (prayer === "Dhuhr") {
        ctx.beginPath(); ctx.arc(20, 20, 7, 0, 2 * Math.PI); ctx.fill()
        for (var i = 0; i < 8; ++i) {
            var a = i * Math.PI / 4
            ctx.beginPath()
            ctx.moveTo(20 + 10 * Math.cos(a), 20 + 10 * Math.sin(a))
            ctx.lineTo(20 + 15 * Math.cos(a), 20 + 15 * Math.sin(a))
            ctx.stroke()
        }
    } else {
        var horizon = prayer === "Maghrib" ? 26 : 25
        ctx.beginPath(); ctx.arc(20, horizon, 9, Math.PI, 2 * Math.PI); ctx.fill()
        ctx.beginPath(); ctx.moveTo(5, horizon + 2); ctx.lineTo(35, horizon + 2); ctx.stroke()
        if (prayer === "Maghrib") {
            ctx.save(); ctx.translate(20, horizon + 7); ctx.scale(8, 1.5)
            ctx.beginPath(); ctx.arc(0, 0, 1, 0, 2 * Math.PI); ctx.fill(); ctx.restore()
        }
        if (prayer !== "Maghrib") {
            for (var j = 0; j < 3; ++j) {
                var angle = Math.PI + (j + 1) * Math.PI / 4
                ctx.beginPath()
                ctx.moveTo(20 + 12 * Math.cos(angle), horizon + 12 * Math.sin(angle))
                ctx.lineTo(20 + 16 * Math.cos(angle), horizon + 16 * Math.sin(angle))
                ctx.stroke()
            }
        }
    }
    ctx.restore()
}

function drawMosque(ctx, width, height) {
    ctx.clearRect(0, 0, width, height)
    ctx.strokeStyle = "#ffc34d"; ctx.lineWidth = 1.5
    ctx.lineJoin = "round"; ctx.lineCap = "round"
    // Dome, prayer hall and three arched openings.
    ctx.beginPath(); ctx.moveTo(2, 27); ctx.lineTo(2, 17)
    ctx.lineTo(23, 17); ctx.moveTo(4, 17)
    ctx.bezierCurveTo(4, 11, 12, 12, 13, 6)
    ctx.bezierCurveTo(14, 12, 22, 11, 22, 17)
    for (var x = 5; x <= 17; x += 6) {
        ctx.moveTo(x, 27); ctx.lineTo(x, 22)
        ctx.arc(x + 2, 22, 2, Math.PI, 2 * Math.PI)
        ctx.lineTo(x + 4, 27)
    }
    // One slim minaret with a balcony and a pointed cap.
    ctx.moveTo(24, 27); ctx.lineTo(24, 10)
    ctx.moveTo(28, 27); ctx.lineTo(28, 10)
    ctx.moveTo(23, 10); ctx.lineTo(29, 10)
    ctx.moveTo(24, 9); ctx.lineTo(24, 6); ctx.lineTo(26, 2)
    ctx.lineTo(28, 6); ctx.lineTo(28, 9)
    ctx.moveTo(1, 27); ctx.lineTo(29, 27); ctx.stroke()
}

function drawRepeat(c, width, height, mode) {
    c.clearRect(0, 0, width, height)
    var gold = c.createLinearGradient(0, 3, 0, 34)
    gold.addColorStop(0, "#ffdc86"); gold.addColorStop(1, "#d79a2b")
    c.strokeStyle = gold; c.fillStyle = gold; c.lineWidth = 3.2; c.lineCap = "round"; c.lineJoin = "round"
    c.beginPath(); c.moveTo(5, 15); c.lineTo(5, 12); c.quadraticCurveTo(5, 7, 10, 7); c.lineTo(26, 7); c.stroke()
    c.beginPath(); c.moveTo(23, 2); c.lineTo(30, 7); c.lineTo(23, 12); c.closePath(); c.fill()
    c.beginPath(); c.moveTo(mode === "album" ? 26 : 17, 28); c.lineTo(9, 28); c.stroke()
    c.beginPath(); c.moveTo(13, 23); c.lineTo(6, 28); c.lineTo(13, 33); c.closePath(); c.fill()
    if (mode === "album") {
        c.beginPath(); c.moveTo(26, 28); c.quadraticCurveTo(32, 28, 32, 23); c.lineTo(32, 18); c.stroke()
        c.beginPath(); c.moveTo(12, 16); c.lineTo(18, 13); c.lineTo(24, 16); c.lineTo(18, 19); c.closePath(); c.fill()
        c.lineWidth = 1.7
        for (var i = 0; i < 2; i++) { var y = 19 + i * 3; c.beginPath(); c.moveTo(12, y); c.lineTo(18, y + 3); c.lineTo(24, y); c.stroke() }
    } else if (mode === "track") {
        c.beginPath(); c.arc(27, 27, 6.5, 0, Math.PI * 2); c.fill()
        c.fillStyle = "#101d33"; c.font = "bold 10px sans-serif"; c.textAlign = "center"; c.textBaseline = "middle"; c.fillText("1", 27, 27)
    } else {
        c.fillRect(21, 21, 12, 12)
    }
}

function drawStopwatch(c, width, height) {
    c.clearRect(0, 0, width, height)
    c.strokeStyle = "#ffc968"; c.lineWidth = 2; c.lineCap = "round"; c.lineJoin = "round"
    c.beginPath(); c.arc(13, 15, 9.5, 0, Math.PI * 2); c.stroke()
    c.beginPath(); c.moveTo(13, 2); c.lineTo(13, 5.5); c.moveTo(10, 2); c.lineTo(16, 2); c.stroke()
    c.beginPath(); c.moveTo(20, 6); c.lineTo(21.5, 4.5); c.stroke()
    c.beginPath(); c.moveTo(13, 9); c.lineTo(13, 15); c.lineTo(18, 15); c.stroke()
}

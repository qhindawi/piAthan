import QtQuick 2.12
import "classic_web/icons.js" as Icons

Canvas {
    property string category: "date"
    property string kind: "calendar"
    property var weatherCode: null
    property bool layeredClouds: false
    implicitWidth: 32
    implicitHeight: 32

    onCategoryChanged: requestPaint()
    onKindChanged: requestPaint()
    onWeatherCodeChanged: requestPaint()
    onLayeredCloudsChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var context = getContext("2d")
        if (category === "weather")
            Icons.drawWeather(context, width, height, weatherCode, layeredClouds)
        else if (category === "prayer")
            Icons.drawPrayer(context, width, height, kind)
        else
            Icons.drawDate(context, width, height, kind)
    }
}

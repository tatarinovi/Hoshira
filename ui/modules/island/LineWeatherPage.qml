pragma ComponentBehavior: Bound
import QtQuick
import "../../services"

Item {
    id: page
    required property WeatherService weather
    signal dismiss()
    signal chooseCity()
    implicitWidth: 540
    implicitHeight: 356

    WeatherPane {
        anchors.fill: parent
        weather: page.weather
        onBack: page.dismiss()
        onChooseCity: page.chooseCity()
    }
}

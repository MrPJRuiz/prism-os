import QtQuick
import QtCore as Core
import QtTest
import "PrismScene.js" as Prism
TestCase {
    name: "Prism"
    Core.Settings {
        id: cache
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.GenericCacheLocation) + "/prism-weather.ini"
    }
    Core.Settings { id: reader; location: cache.location }
    function test_weather() {
        const n = Date.now()
        cache.setValue("topbar", n+"|weather-showers|0")
        cache.sync()
        reader.sync()
        verify(Prism.scene(n,[reader.value("topbar","")]).endsWith("-rain-4K.png"))
    }
}

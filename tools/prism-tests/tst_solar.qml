import QtQuick
import QtCore as Core
import QtTest
import "PrismScene.js" as Prism

TestCase {
    name: "PrismSolar"
    Core.Settings {
        id: calendar
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.TempLocation) + "/prism-solar-test.ini"
    }
    Core.Settings {
        id: reader
        location: calendar.location
    }
    function test_schedule() {
        calendar.setValue("expires", "1900000000000")
        calendar.setValue("events", "1800000000000:night 1800000001000:dawn 1800000002000:day")
        calendar.sync()
        compare(Prism.period(reader, 1800000000999), "night")
        compare(Prism.period(reader, 1800000001000), "dawn")
        compare(Prism.period(reader, 1800000002000), "day")
    }
}

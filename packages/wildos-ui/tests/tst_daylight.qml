import QtQuick
import QtTest
import WildOS.UI as UI

TestCase {
    name: "Daylight"

    function test_boundaries() {
        const cases = [[0, 0, 4], [4, 59, 4], [5, 0, 0], [6, 59, 0],
                       [7, 0, 1], [9, 59, 1], [12, 0, 2], [14, 0, 1],
                       [17, 0, 3], [18, 59, 3], [19, 0, 4], [23, 59, 4]];
        for (const [hour, minute, index] of cases)
            compare(UI.Daylight.sceneAt(new Date(2026, 11, 18, hour, minute).getTime(), null), index);
    }

    function test_location() {
        compare(UI.Daylight.coordinates("48.8566, 2.3522"), "48.86, 2.35");
        compare(UI.Daylight.coordinates("-90, +180"), "-90.00, 180.00");
        for (const value of ["", "1,", "1,2,3", "a,b", "-91,0", "1,181", "1e2,0"])
            compare(UI.Daylight.coordinates(value), "");
    }

    function test_forecast() {
        const ms = new Date(2026, 11, 18, 12).getTime();
        const data = { daily: { sunrise: [ms / 1000 - 14400], sunset: [ms / 1000 + 14400] },
                       current: { weather_code: 0 } };
        compare(UI.Daylight.sceneAt(ms, UI.Daylight.parseReport(data, ms)), 2);
        data.current.weather_code = 3;
        const cloudy = UI.Daylight.parseReport(data, ms);
        compare(UI.Daylight.sceneAt(ms, cloudy), 1);
        compare(UI.Daylight.sceneAt(ms - 14400000, cloudy), 0);
        compare(UI.Daylight.sceneAt(ms + 14400000, cloudy), 3);
        compare(UI.Daylight.parseReport(data, ms + 86400000), null);
        data.daily.sunset[0] = 0;
        compare(UI.Daylight.parseReport(data, ms), null);
        UI.Daylight.now = ms;
        UI.Daylight.report = cloudy;
        verify(UI.Daylight.usingWeather);
        UI.Daylight.now += 3600000;
        verify(!UI.Daylight.usingWeather);
        UI.Daylight.report = null;
    }

    function test_sceneAccents() {
        const seen = [];
        for (let i = 0; i < UI.Daylight.scenes.length; ++i) {
            const colour = UI.Daylight.accentFor(UI.Daylight.picture(i));
            verify(/^#[0-9a-f]{6}$/.test(colour));
            verify(!seen.includes(colour));
            seen.push(colour);
        }
        compare(UI.Daylight.accentFor("/tmp/photo.jpg"), "");
        compare(UI.Daylight.accentFor(UI.Daylight.automatic), seen[UI.Daylight.current]);
    }

    function test_fixedPicture() {
        const fixed = UI.Daylight.picture(4);
        compare(UI.Daylight.resolve(fixed), fixed);
        compare(UI.Daylight.resolve("/tmp/photo.png"), "/tmp/photo.png");
        compare(UI.Daylight.resolve(UI.Daylight.automatic), UI.Daylight.picture(UI.Daylight.current));
    }
}

import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";
import assert from "node:assert/strict";

const js = readFileSync("packages/wildos-shell/wallpaper/plasma-image/PrismScene.js", "utf8");
const scene = runInNewContext(js + "\nscene");
const periods = { 5: "sunrise", 7: "morning", 11: "day", 17: "sunset", 19: "dusk", 21: "night" };
for (const [hour, period] of Object.entries(periods)) {
    const t = new Date(2026, 5, 1, Number(hour)).getTime();
    for (const [effect, report] of Object.entries({
        clear: "clear|0", rain: "showers-scattered|36", snow: "snow|45", wind: "clouds|30"
    })) {
        const file = scene(t, ["", t + "|weather-" + report]);
        assert.equal(file, period + "-" + effect + "-4K.png");
        const png = readFileSync("assets/backgrounds/prism-city/" + file);
        assert.equal(png.readUInt32BE(16), 3840);
        assert.equal(png.readUInt32BE(20), 2160);
    }
    const clear = period + "-clear-4K.png";
    assert.equal(scene(t, []), clear);
    assert.equal(scene(t, [(t - 5400000) + "|weather-rain|0"]), clear);
    assert.equal(scene(t, [(t + 1000) + "|weather-snow|0"]), clear);
    assert.equal(scene(t, [t + "|weather-clear|0", (t - 500) + "|weather-storm|0"]), clear);
}
console.log("Passed all 24 UHD scenes and weather fallbacks");

const wallpaper = readFileSync("packages/wildos-shell/wallpaper/plasma-image/main.qml", "utf8");
const prefs = new Map();
const state = {
    root: { prismActive: true }, Prism: { scene }, request: null,
    online: { sync() {}, value: () => false },
    reports: { sync() {}, value: (k, fallback) => prefs.get(k) ?? fallback, setValue: (k, v) => prefs.set(k, v) }
};
runInNewContext(wallpaper.slice(wallpaper.indexOf("function allowed()"), wallpaper.indexOf("Core.Settings {\n        id: reports")), state);
const requests = [];
state.fetchJson = (url, done) => requests.push({url, done});
state.updateWeather();
assert.equal(requests.length, 0);
state.online.value = () => true;
state.updateWeather();
assert.equal(requests.length, 1);
requests[0].done({success: true, latitude: 42.4932, longitude: -82.983});
assert.match(requests[1].url, /latitude=42\.5&longitude=-83\.0&/);
requests[1].done({current: {weather_code: 73, wind_speed_10m: 8}});
assert.match(state.root.prismImage, /-snow-4K.png$/);
state.updateWeather();
assert.equal(requests.length, 2);
state.online.value = () => false;
state.updateWeather();
assert.equal(prefs.get("local"), "");
assert.match(state.root.prismImage, /-clear-4K.png$/);
console.log("Passed wallpaper consent, rounded coordinates, refresh interval and opt-out");

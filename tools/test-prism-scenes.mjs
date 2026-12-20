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

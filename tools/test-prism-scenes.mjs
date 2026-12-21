import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";
import assert from "node:assert/strict";

const dir = "packages/prismos-shell/wallpaper/plasma-image/";
const js = readFileSync(dir + "PrismScene.js", "utf8");
const { period, image } = runInNewContext(js + "\n({period, image})");
const solar = { sync() {}, value(key) { return this[key]; },
    expires: "9000", events: "0:night 2000:dawn 4000:day 6000:sunset 8000:night" };
for (const [i, name] of ["dawn", "day", "sunset", "night"].entries()) {
    const boundary = 2000 * (i + 1);
    assert.notEqual(period(solar, boundary - 1), name);
    assert.equal(period(solar, boundary), name);
    const file = name + "-4K.png";
    assert.equal(image(name), "file:///usr/share/wallpapers/PrismIdle/" + file);
    const png = readFileSync("assets/backgrounds/prism-idle/" + file);
    assert.equal(png.readUInt32BE(16), 3840);
    assert.equal(png.readUInt32BE(20), 2160);
}
for (const [minute, name] of [[374,"night"], [375,"dawn"], [465,"day"], [1095,"sunset"], [1185,"night"]]) {
    assert.equal(period(solar, new Date(2026, 0, 1, 0, minute).getTime()), name);
}
assert.doesNotMatch(readFileSync(dir + "main.qml", "utf8"), /XMLHttpRequest|prism-weather|localWeather/);
console.log("Passed four UHD scenes, solar boundaries and expired schedule fallback");

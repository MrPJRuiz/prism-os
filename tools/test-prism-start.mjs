import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const read = path => readFileSync(new URL("../packages/" + path, import.meta.url), "utf8");
const ui = "prismos-branding/files/plasmoids/org.prismos.start/contents/ui/";
const main = read(ui + "main.qml");
const buttons = read(ui + "StartButton.qml");
const migrate = main.match(/function updateSteamPin\(\): void \{[\s\S]*?\n    \}/)[0].replace("(): void", "()");
const legacy = "org.sysvoid.PrismSteam.desktop";
const native = "steam.desktop";
function migratePins(pins, steamAvailable = true, ready = true, writable = true) {
    vm.runInNewContext(migrate + "\nupdateSteamPin()", {
        steamAvailable,
        Plasmoid: {configuration: {favoritesPortedToKAstats: ready}},
        favouriteIndex: id => pins.indexOf(id),
        kickerRoot: {favoritesModel: {
            addFavorite(id, index) { if (writable) pins.splice(index, 0, id); },
            isFavorite: id => pins.includes(id),
            removeFavorite(id) { pins.splice(pins.indexOf(id), 1); },
        }},
    });
    return pins;
}
assert.deepEqual(migratePins(["a", legacy, "b"]), ["a", native, "b"]);
assert.deepEqual(migratePins([legacy, "a", native]), ["a", native]);
assert.deepEqual(migratePins(["a"]), ["a"]);
assert.deepEqual(migratePins([legacy], false), [legacy]);
assert.deepEqual(migratePins([legacy], true, false), [legacy]);
assert.deepEqual(migratePins([legacy], true, true, false), [legacy]);
const pages = read("prismos-settings/qml/components/Pages.qml");
const translate = s => s;
const helpers = vm.runInNewContext(read(ui + "code/helpers.js").replace(".pragma library", "")
    + "\n({storageId, settingsPages, prismosPages, prismosPageMatches})",
    { QT_TR_NOOP: translate, qsTr: translate });
const targetIds = new Set([
    ...Object.values(helpers.settingsPages).map(entry => entry[2]),
    ...helpers.prismosPages.map(entry => entry.page),
    ...Array.from((main + buttons).matchAll(/openSettingsPage\("([\w-]+)"\)/g), m => m[1]),
]);
for (const id of targetIds)
    assert.ok(pages.includes('"' + id + '": {'), "Missing Settings page " + id);
for (const term of ["SSH", "openssh", "sftp", "remote login"])
    assert.ok(helpers.prismosPageMatches(term).some(entry => entry.page === "ssh"), term);
assert.ok(helpers.prismosPageMatches("ssh").some(entry => entry.page === "ssh" && entry.named));

// Run the actual QML lookup against both Kicker ID formats.
const lookup = main.match(/function appRow\(desktopId: string\): int \{[\s\S]*?\n    \}/)[0]
    .replace("desktopId: string): int", "desktopId)");
const ids = [...new Set(Array.from((main + buttons).matchAll(/(?:appRow|has|launchApp)\("([^"]+\.desktop)"/g), m => m[1]))];
assert.ok(ids.includes("org.prismos.settings.desktop"));
for (const prefix of ["", "applications:"]) {
    const appIndex = { count: ids.length, objectAt: i => ({ favoriteId: prefix + ids[i] }) };
    const row = vm.runInNewContext("(" + lookup + ")", { Helpers: helpers, start: { appIndex } });
    ids.forEach((id, i) => {
        assert.equal(row(id), i);
        assert.equal(row("applications:" + id), i);
    });
    assert.equal(row("missing.desktop"), -1);
    assert.equal(row(""), -1);
}
console.log("Checked", targetIds.size, "Settings targets and", ids.length, "Start launcher IDs");

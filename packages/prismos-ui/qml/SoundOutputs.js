.pragma library

// The outputs a sound card has that its current profile leaves out, shared
// by Settings > Sound and the taskbar's sound flyout so both list the same
// ones. Only the outputs of a card's current profile exist in PipeWire, so
// a desktop's HDMI next to its line out was hidden until the profile was
// switched by hand. On Windows each is a device of its own, always listed.
//
// Cards, profiles and ports are plasma-pa's objects. Kept free of the
// plasma-pa import so apps without it can still load PrismOS.UI; its
// Profile.Availability values are Unknown 0, Available 1, Unavailable 2.

const available = 1;
const unavailable = 2;

function isBluetooth(object) {
    const p = object && object.properties ? object.properties : {};
    return p["device.bus"] === "bluetooth" || p["device.api"] === "bluez5";
}

// The output a profile plays to, whatever its speaker layout: "analog",
// "hdmi", "hdmi-extra1", "iec958", or the output part itself.
function outputFamily(profileName) {
    const out = String(profileName).split("+").find(p => p.startsWith("output:"));
    if (!out) {
        return null;
    }
    const m = /^output:hdmi-(?:stereo|surround71|surround)(-extra\d+)?$/.exec(out);
    if (m) {
        return "hdmi" + (m[1] || "");
    }
    if (/^output:analog-/.test(out)) {
        return "analog";
    }
    if (/^output:iec958-/.test(out)) {
        return "iec958";
    }
    return out.substring(7);
}

// What a profile has besides its output, its microphones mostly.
function profileRest(profileName) {
    return String(profileName).split("+").filter(p => !p.startsWith("output:")).join("+");
}

function isStereo(profileName) {
    const out = String(profileName).split("+").find(p => p.startsWith("output:")) || "";
    return !/surround/.test(out);
}

// The card's own port for an output family, so an output that is not
// playing yet gets the same name and icon it has once it is.
function familyPort(card, family) {
    const ports = card.ports || [];
    let match;
    if (family.startsWith("hdmi")) {
        const n = family === "hdmi" ? "0" : family.substring(10);
        match = p => p.name === "hdmi-output-" + n;
    } else if (family === "analog") {
        match = p => /^analog-output/.test(p.name);
    } else if (family === "iec958") {
        match = p => /^iec958.*output/.test(p.name);
    } else {
        return null;
    }
    let best = null;
    for (let i = 0; i < ports.length; ++i) {
        const p = ports[i];
        if (p && p.availability !== unavailable && match(p)
                && (!best || p.availability === available && best.availability !== available
                    || p.availability === best.availability && p.priority > best.priority)) {
            best = p;
        }
    }
    return best;
}

// [{ card, position, profile, port, name }] for every card's outputs that
// its current profile leaves out, one per output, those marked unplugged
// left out. position is the profile's place in the card's list (what
// activeProfileIndex takes): the output's stereo profile with the same
// microphones as now where there is one, so switching to the screen does
// not take the microphone away. name is the one PipeWire will give the
// output once it plays: the card's name, then the output's.
function idleOutputs(cards) {
    const list = [];
    for (const card of cards || []) {
        if (!card || !card.profiles || isBluetooth(card)) {
            continue;
        }
        const profiles = card.profiles;
        const active = profiles[card.activeProfileIndex];
        const activeFamily = active ? outputFamily(active.name) : null;
        const activeRest = active ? profileRest(active.name) : "";
        const best = {};
        for (let i = 0; i < profiles.length; ++i) {
            const p = profiles[i];
            const family = p ? outputFamily(p.name) : null;
            if (!family || family === activeFamily || p.availability === unavailable) {
                continue;
            }
            const score = [profileRest(p.name) === activeRest ? 1 : 0, isStereo(p.name) ? 1 : 0, p.priority];
            const b = best[family];
            if (!b || score[0] > b.score[0] || score[0] === b.score[0] && (score[1] > b.score[1] || score[1] === b.score[1] && score[2] > b.score[2])) {
                best[family] = { position: i, profile: p, score: score };
            }
        }
        const props = card.properties || {};
        const cardName = props["device.description"] || props["device.product.name"] || "";
        for (const family of Object.keys(best).sort()) {
            const profile = best[family].profile;
            const output = String(profile.description).split(" + ")[0].replace(/ Output$/, "");
            list.push({
                card: card,
                position: best[family].position,
                profile: profile,
                port: familyPort(card, family),
                name: cardName ? cardName + " " + output : output
            });
        }
    }
    return list;
}

// Switches a card to another profile. Returns what followSwitch needs to
// make the output that profile brings the default once it turns up: the
// card, and the outputs it had before, as they can still be listed for a
// moment.
function switchProfile(card, position, sinks) {
    if (!card || card.activeProfileIndex === position) {
        return null;
    }
    const pending = {
        cardIndex: card.index,
        from: (sinks || []).filter(s => s && s.cardIndex === card.index).map(s => s.name)
    };
    card.activeProfileIndex = position;
    return pending;
}

// Makes the new output of a switched card the default once it is there.
// True when done, so the caller can forget the switch.
function followSwitch(pending, sinks) {
    if (!pending) {
        return false;
    }
    for (const sink of sinks || []) {
        if (sink && sink.cardIndex === pending.cardIndex && pending.from.indexOf(sink.name) < 0) {
            sink.default = true;
            return true;
        }
    }
    return false;
}

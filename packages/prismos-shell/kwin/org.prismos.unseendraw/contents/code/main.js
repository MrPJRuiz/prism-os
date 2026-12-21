// Start draws its pop-up once while signing in, so the first click opens it
// at once (prismos-shell's CompactApplet). That draw is meant to be covered by
// the sign-in splash, but the splash can already be clearing, or gone, when
// it comes, and then Start was seen flashing up beside its button (#267).
// So the window never shows at all: while it draws, the applet gives it the
// title below, and this keeps it fully transparent, its shadow and blurred
// backdrop included, and lets it go with no closing animation. The grabs
// keep KWin's other pop-up effects off it.
//
// If Start is opened for real during the draw, the applet puts its title
// back and the window shows from its next frame.

"use strict";

const title = "Prism OS unseen draw";

// KWin adds " <2>" when two windows share a caption, as two screens' Starts
// drawing at once would.
function ours(w) {
    return w.caption.startsWith(title);
}

function conceal(w) {
    effect.grab(w, Effect.WindowAddedGrabRole, true);
    w.prismosUnseen = set({
        window: w,
        duration: 1,
        animations: [{ type: Effect.Opacity, to: 0.0 }]
    });
}

function reveal(w) {
    if (w.prismosUnseen === undefined) {
        return;
    }
    cancel(w.prismosUnseen);
    delete w.prismosUnseen;
    effect.ungrab(w, Effect.WindowAddedGrabRole);
}

// Each commit from the window comes with damage, so a title put back while
// it is on screen is seen by its next frame.
function watch(w) {
    if (w.prismosUnseenWatched) {
        return;
    }
    w.prismosUnseenWatched = true;
    w.windowDamaged.connect(() => {
        if (w.prismosUnseen !== undefined && !ours(w)) {
            reveal(w);
        }
    });
}

effects.windowAdded.connect(w => {
    if (!ours(w)) {
        return;
    }
    watch(w);
    conceal(w);
});

effects.windowClosed.connect(w => {
    if (w.prismosUnseen === undefined) {
        return;
    }
    // Grabbed with nothing to play, so it goes at once instead of fading or
    // sliding out on screen.
    effect.grab(w, Effect.WindowClosedGrabRole, true);
    cancel(w.prismosUnseen);
    delete w.prismosUnseen;
});

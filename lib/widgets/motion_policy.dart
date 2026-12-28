/// Límites comunes: sin pausas ni animaciones infinitas.
const motionFeedbackMs = 120;
const motionSelectionMs = 180;
const motionEntranceMs = 220;

bool motionAllowed({required bool enabled, required bool reducedBySystem}) =>
    enabled && !reducedBySystem;

int motionMilliseconds(bool allowed, int requested) =>
    allowed ? requested.clamp(0, 260) : 0;

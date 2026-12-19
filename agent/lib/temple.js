// Temple touchpad input arbitration verified across AIUI Studio simulator & glasses.
// Every temple gesture can deliver GlobalHook before Enter / ArrowUp / ArrowDown.

export const GLOBAL_HOOK_HOLD_MS = 280;
export const GESTURE_ECHO_MS = 700;
export const TAP_GUARD_MS = 550;
export const SWIPE_GUARD_MS = 50;

export function createActionGuard(now, gapMs) {
  let last = -Infinity;
  return function accept() {
    const t = now();
    if (t - last < gapMs) return false;
    last = t;
    return true;
  };
}

export function createTempleInput(options) {
  const now = options.now;
  const schedule = options.schedule;
  const cancel = options.cancel;
  const onLoneGlobalHook = options.onLoneGlobalHook;
  const holdMs = options.holdMs === undefined ? GLOBAL_HOOK_HOLD_MS : options.holdMs;
  const echoMs = options.echoMs === undefined ? GESTURE_ECHO_MS : options.echoMs;
  let pending = null;
  let lastGestureAt = -Infinity;

  function clearPending() {
    if (Number.isInteger(pending) && pending >= 0) cancel(pending);
    pending = null;
  }

  return {
    gestureKeyDown() {
      clearPending();
    },
    gestureKeyUp() {
      clearPending();
      lastGestureAt = now();
    },
    globalHookUp() {
      if (now() - lastGestureAt < echoMs) return false;
      clearPending();
      pending = schedule(() => {
        pending = null;
        onLoneGlobalHook();
      }, holdMs);
      return true;
    },
    isPending() {
      return pending !== null;
    },
    dispose() {
      clearPending();
    }
  };
}

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createTempleInput, createActionGuard } from '../agent/lib/temple.js';

describe('temple input arbitration', () => {
  it('suppresses GlobalHook echo after Enter keyup', () => {
    let t = 1000;
    let loneTaps = 0;
    const timers = new Map();
    let nextId = 1;
    const temple = createTempleInput({
      now: () => t,
      schedule: (fn) => {
        const id = nextId++;
        timers.set(id, fn);
        return id;
      },
      cancel: (id) => timers.delete(id),
      onLoneGlobalHook: () => { loneTaps += 1; }
    });

    temple.gestureKeyDown();
    temple.gestureKeyUp();
    t += 50;
    assert.equal(temple.globalHookUp(), false);
    assert.equal(loneTaps, 0);
  });

  it('debounces rapid duplicate taps via createActionGuard', () => {
    let t = 1000;
    const guard = createActionGuard(() => t, 500);
    assert.equal(guard(), true);
    t += 100;
    assert.equal(guard(), false);
    t += 450;
    assert.equal(guard(), true);
  });
});

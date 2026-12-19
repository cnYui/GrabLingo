// IMU stationary guard for outdoor Street BINGO (hunter) mode.
// Detects walking jitter from Accelerometer readings so the camera reticle
// hides while walking and re-appears once the user stops steadily.

export const GRAVITY_MPS2 = 9.81;
export const WINDOW_SIZE = 10;
export const MOTION_JITTER_THRESHOLD = 1.65;
export const STEADY_SAMPLES_REQUIRED = 6;

export function createStationaryGuard(options = {}) {
  const threshold = options.threshold === undefined ? MOTION_JITTER_THRESHOLD : options.threshold;
  const steadyRequired = options.steadyRequired === undefined ? STEADY_SAMPLES_REQUIRED : options.steadyRequired;
  const windowSize = options.windowSize === undefined ? WINDOW_SIZE : options.windowSize;
  const samples = [];
  let steadyCount = 0;
  let moving = false;

  function pushReading(x, y, z) {
    if (
      typeof x !== 'number' || !Number.isFinite(x) ||
      typeof y !== 'number' || !Number.isFinite(y) ||
      typeof z !== 'number' || !Number.isFinite(z)
    ) {
      return state();
    }
    const mag = Math.sqrt(x * x + y * y + z * z);
    const dev = Math.abs(mag - GRAVITY_MPS2);
    samples.push(dev);
    if (samples.length > windowSize) samples.shift();

    let peak = 0;
    let sum = 0;
    for (let i = 0; i < samples.length; i += 1) {
      const v = samples[i];
      if (v > peak) peak = v;
      sum += v;
    }
    const avg = sum / samples.length;

    if (peak > threshold * 1.4 || avg > threshold) {
      moving = true;
      steadyCount = 0;
    } else if (moving) {
      steadyCount += 1;
      if (steadyCount >= steadyRequired) {
        moving = false;
      }
    }
    return state();
  }

  function state() {
    return {
      moving,
      readyToSnap: !moving,
      sampleCount: samples.length,
      steadyCount
    };
  }

  function reset() {
    samples.length = 0;
    steadyCount = 0;
    moving = false;
  }

  return { pushReading, state, reset };
}

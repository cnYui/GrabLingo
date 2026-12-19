// Accelerated English TTS helpers & broadcast lock timing utilities.
// Strips slow pause markers, decodes PCM chunks for Web Audio playbackRate > 1.0,
// and computes deterministic fallback / watchdog durations.

export const DEFAULT_SPEECH_RATE = 1.34;
export const POST_SPEECH_CUSHION_MS = 140;

export function sanitizeBriskPrompt(text) {
  if (typeof text !== 'string') return '';
  return text
    .replace(/[\r\n]+/g, ' ')
    .replace(/\.{2,}/g, ' ')
    .replace(/…+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

export function estimateSpeechDurationMs(text, rate = DEFAULT_SPEECH_RATE) {
  const clean = sanitizeBriskPrompt(text);
  if (!clean) return 700;
  const words = clean.split(' ').filter(Boolean).length;
  const safeRate = Number.isFinite(rate) && rate > 0.5 ? rate : DEFAULT_SPEECH_RATE;
  // Brisk ~245ms/word + 420ms startup latency, scaled by playbackRate
  const estimated = Math.round((words * 245 + 420) / safeRate);
  return Math.max(1200, Math.min(3800, estimated));
}

export function computeWatchdogMs(text, rate = DEFAULT_SPEECH_RATE) {
  return estimateSpeechDurationMs(text, rate) + 1800;
}

export function concatUint8Chunks(chunks) {
  if (!Array.isArray(chunks) || chunks.length === 0) return new Uint8Array(0);
  let total = 0;
  for (let i = 0; i < chunks.length; i += 1) {
    total += chunks[i] ? chunks[i].byteLength : 0;
  }
  const merged = new Uint8Array(total);
  let offset = 0;
  for (let i = 0; i < chunks.length; i += 1) {
    const c = chunks[i];
    if (c && c.byteLength > 0) {
      merged.set(c, offset);
      offset += c.byteLength;
    }
  }
  return merged;
}

export function pcmBytesToFloat32Mono(bytes, sampleFormat = 's16', channels = 1) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength === 0) {
    return new Float32Array(0);
  }
  const ch = Math.max(1, Number(channels) || 1);

  if (sampleFormat === 'f32') {
    const usableBytes = bytes.byteLength - (bytes.byteLength % 4);
    const view = new DataView(bytes.buffer, bytes.byteOffset, usableBytes);
    const totalSamples = usableBytes / 4;
    const frameCount = Math.floor(totalSamples / ch);
    const out = new Float32Array(frameCount);
    for (let f = 0; f < frameCount; f += 1) {
      let sum = 0;
      for (let c = 0; c < ch; c += 1) {
        sum += view.getFloat32((f * ch + c) * 4, true);
      }
      out[f] = Math.max(-1, Math.min(1, sum / ch));
    }
    return out;
  }

  // Default signed 16-bit little-endian PCM ('s16')
  const usableBytes = bytes.byteLength - (bytes.byteLength % 2);
  const view = new DataView(bytes.buffer, bytes.byteOffset, usableBytes);
  const totalSamples = usableBytes / 2;
  const frameCount = Math.floor(totalSamples / ch);
  const out = new Float32Array(frameCount);
  for (let f = 0; f < frameCount; f += 1) {
    let sum = 0;
    for (let c = 0; c < ch; c += 1) {
      sum += view.getInt16((f * ch + c) * 2, true) / 32768;
    }
    out[f] = Math.max(-1, Math.min(1, sum / ch));
  }
  return out;
}

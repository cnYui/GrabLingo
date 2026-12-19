import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  sanitizeBriskPrompt,
  estimateSpeechDurationMs,
  computeWatchdogMs,
  concatUint8Chunks,
  pcmBytesToFloat32Mono
} from '../agent/lib/tts_controller.js';
import { FETCH_QUESTS, DIFFICULTY_TIERS } from '../agent/lib/curriculum.js';

describe('accelerated TTS & broadcast lock utilities', () => {
  it('strips ellipsis pause markers for brisk playback', () => {
    assert.equal(
      sanitizeBriskPrompt('Cross your ... index ... and middle fingers!'),
      'Cross your index and middle fingers!'
    );
  });

  it('decodes s16 PCM chunks accurately for Web Audio playbackRate acceleration', () => {
    const buf = new ArrayBuffer(4);
    const view = new DataView(buf);
    view.setInt16(0, 16384, true);
    view.setInt16(2, -16384, true);
    const merged = concatUint8Chunks([new Uint8Array(buf.slice(0, 2)), new Uint8Array(buf.slice(2, 4))]);
    const floatSamples = pcmBytesToFloat32Mono(merged, 's16', 1);
    assert.equal(floatSamples.length, 2);
    assert.ok(Math.abs(floatSamples[0] - 0.5) < 0.001);
    assert.ok(Math.abs(floatSamples[1] + 0.5) < 0.001);
  });

  it('scales estimated speech duration faster at higher speechRate and sets watchdog ceiling', () => {
    const sentence = 'Coil up a charging cord into neat loops in your palm.';
    const d1 = estimateSpeechDurationMs(sentence, 1.0);
    const dFast = estimateSpeechDurationMs(sentence, 1.32);
    assert.ok(dFast < d1);
    assert.ok(computeWatchdogMs(sentence, 1.32) > dFast + 1000);
  });

  it('ensures upgraded FETCH_QUESTS contain hands-on actions/collocations without slow ... pauses', () => {
    assert.ok(FETCH_QUESTS.length >= 16);
    for (const q of FETCH_QUESTS) {
      assert.equal(q.promptEn.includes('...'), false, 'promptEn must not contain slow ... pauses: ' + q.id);
    }
    assert.ok(DIFFICULTY_TIERS.every((t) => t.speechRate >= 1.2));
  });
});

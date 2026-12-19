import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  NO_IMAGE_TOKEN,
  isNoImageReply,
  parseQuestEvaluation,
  parseScanResult,
  scoreSpokenReply,
  simulateDemoOutcome
} from '../agent/lib/evaluator.js';

describe('evaluator', () => {
  it('detects NO_IMAGE without hallucinating feedback', () => {
    assert.equal(isNoImageReply(NO_IMAGE_TOKEN), true);
    const out = parseQuestEvaluation('NO_IMAGE.', ['ceramic', 'mug']);
    assert.equal(out.verdict, 'no_image');
    assert.equal(out.chunks.every((c) => !c.ok), true);
  });

  it('parses fenced JSON and promotes mixed chunks to partial credit', () => {
    const raw = '```json\n{"verdict":"miss","detectedObject":"plastic cup","chunks":[{"word":"cup","ok":true},{"word":"ceramic","ok":false}],"feedbackZh":"杯子对啦，再找陶瓷材质！","retryWord":"ceramic"}\n```';
    const out = parseQuestEvaluation(raw, ['ceramic', 'cup']);
    assert.equal(out.verdict, 'partial');
    assert.equal(out.retryWord, 'ceramic');
    assert.equal(out.chunks.length, 2);
  });

  it('parses scan card payload cleanly', () => {
    const out = parseScanResult('{"word":"coaster","phonetic":"/ˈkoʊstər/","zh":"杯垫","example":"Put the mug on the coaster.","feedbackZh":"已收录！"}');
    assert.equal(out.ok, true);
    assert.equal(out.word, 'coaster');
    assert.equal(out.zh, '杯垫');
  });

  it('scores spoken roleplay phrases and simulates offline demo modes', () => {
    const step = { chunks: ['Here you go'], expectedPhrases: ['here you go', 'no problem'] };
    assert.equal(scoreSpokenReply('Sure, here you go!', step).verdict, 'pass');
    assert.equal(scoreSpokenReply('', step).verdict, 'miss');

    const benchDemo = simulateDemoOutcome('bench', 1, { chunks: ['eraser', 'right'] });
    assert.equal(benchDemo.verdict, 'occluded');
  });
});

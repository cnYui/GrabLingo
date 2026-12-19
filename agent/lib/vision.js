// OpenAI-compatible vision relay client with friendly Chinese errors.

export const DEFAULT_VISION_TIMEOUT_MS = 90000;

function trimmed(value) {
  return typeof value === 'string' ? value.trim() : '';
}

export function errorMessage(error) {
  if (!error) return '未知错误';
  if (typeof error === 'string') return error;
  if (typeof error.message === 'string' && error.message) return error.message;
  return String(error);
}

function clampMessage(value, limit) {
  const chars = Array.from(String(value));
  return chars.length <= limit ? chars.join('') : chars.slice(0, limit).join('') + '…';
}

export function visionConfigured(config) {
  if (!config || config.enabled === false) return false;
  return trimmed(config.apiKey).length > 0 &&
    /^https:\/\/\S+$/.test(trimmed(config.baseUrl)) &&
    trimmed(config.model).length > 0;
}

export function chatCompletionsUrl(baseUrl) {
  return trimmed(baseUrl).replace(/\/+$/, '') + '/chat/completions';
}

export function buildVisionRequest(config, messages, signal) {
  const timeout = Number.isInteger(config.timeoutMs) && config.timeoutMs > 0
    ? config.timeoutMs
    : DEFAULT_VISION_TIMEOUT_MS;
  const body = { model: trimmed(config.model), messages, stream: false };
  const effort = trimmed(config.reasoningEffort);
  if (effort) body.reasoning_effort = effort;
  const init = {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      authorization: 'Bearer ' + trimmed(config.apiKey)
    },
    body: JSON.stringify(body),
    timeout
  };
  if (signal) init.signal = signal;
  return { url: chatCompletionsUrl(config.baseUrl), init };
}

export function parseVisionResponse(data) {
  if (data && data.error) {
    const err = data.error;
    const text = typeof err === 'string' ? err : (err.message || JSON.stringify(err));
    throw new Error('模型服务返回错误：' + clampMessage(text, 80));
  }
  const choice = data && Array.isArray(data.choices) ? data.choices[0] : null;
  const content = choice && choice.message ? choice.message.content : null;
  if (typeof content === 'string' && content.trim()) return content;
  if (Array.isArray(content)) {
    const text = content.map((part) => {
      if (typeof part === 'string') return part;
      return part && typeof part.text === 'string' ? part.text : '';
    }).join('');
    if (text.trim()) return text;
  }
  throw new Error('模型没有返回有效文本');
}

export async function callVision(fetchFn, config, messages, signal) {
  if (typeof fetchFn !== 'function') throw new Error('当前环境不支持网络请求');
  const req = buildVisionRequest(config, messages, signal);
  let res;
  try {
    res = await fetchFn(req.url, req.init);
  } catch (err) {
    throw new Error('连接视觉中转站失败：' + clampMessage(errorMessage(err), 60));
  }
  const text = await res.text();
  if (!res.ok) {
    throw new Error('视觉接口异常（HTTP ' + res.status + '）');
  }
  let data;
  try {
    data = JSON.parse(text);
  } catch (ignored) {
    throw new Error('视觉接口返回的不是有效 JSON');
  }
  return parseVisionResponse(data);
}

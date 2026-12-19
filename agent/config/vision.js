// OpenAI-compatible vision relay config. Empty apiKey automatically falls back to host LanguageModel.
export default {
  enabled: true,
  baseUrl: 'https://api2.ai-genesis.app/v1',
  model: 'gpt-5.5',
  reasoningEffort: 'medium',
  apiKey: '',
  timeoutMs: 90000
};

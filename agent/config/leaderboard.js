// Optional HTTPS cloud leaderboard endpoint.
// When endpointUrl is empty, leaderboard uses real Rokid getProfile() avatar/nickname
// merged into the local Weekly League board, and automatically syncs online once configured.
export default {
  endpointUrl: '',
  timeoutMs: 4500
};

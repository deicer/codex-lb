## 1. Timeout handling

- [x] 1.1 Map `asyncio.TimeoutError` during compact request send/read to `502 upstream_unavailable`.
- [x] 1.2 Map compact response body-read timeout to the same handled error envelope.
- [x] 1.3 Increase the compact read timeout window so slow upstream compaction can complete.

## 2. Verification

- [x] 2.1 Add unit tests for compact request timeout and compact body-read timeout.
- [x] 2.2 Run targeted unit tests for proxy timeout handling.

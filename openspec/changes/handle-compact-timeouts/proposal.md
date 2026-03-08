## Why

`/backend-api/codex/responses/compact` can take longer than the hard-coded 60 second read window when the upstream compaction path is slow. Today that timeout bubbles out as an unhandled `asyncio.TimeoutError`, which turns a recoverable upstream timeout into HTTP 500 and breaks Codex chat flow during automatic context compaction.

## What Changes

- Handle upstream compact request timeouts as OpenAI-style `502 upstream_unavailable` errors instead of internal server errors.
- Treat compact response body-read timeouts the same way.
- Use a longer compact read timeout so slow-but-valid upstream compaction responses can complete.

## Capabilities

### New Capabilities
- `none`: None.

### Modified Capabilities
- `responses-api-compat`: Compact Responses timeouts are surfaced as handled upstream errors.

## Impact

- Proxy upstream client timeout/error mapping in `app/core/clients/proxy.py`.
- Unit coverage for compact timeout handling.
- Responses compatibility spec delta.

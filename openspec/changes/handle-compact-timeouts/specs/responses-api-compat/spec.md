## MODIFIED Requirements

### Requirement: Non-streaming Responses return a full response object
When `stream` is `false` or omitted, the service MUST return a JSON response object consistent with OpenAI Responses API, including `id`, `object: "response"`, `status`, `output`, and `usage` when available.

#### Scenario: Compact upstream request times out before headers
- **WHEN** the upstream compact request times out before a response is received
- **THEN** the service returns HTTP 502 with an OpenAI-style error envelope using code `upstream_unavailable`

#### Scenario: Compact upstream response times out while reading body
- **WHEN** the upstream compact request is accepted but times out while the proxy reads the JSON response body
- **THEN** the service returns HTTP 502 with an OpenAI-style error envelope using code `upstream_unavailable`

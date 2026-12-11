---
name: waxum
description: Use the waxum WhatsApp API gateway on the homelab phone - REST API to manage WhatsApp sessions, send messages and media, handle chats, groups and webhooks.
---

# waxum (WhatsApp API gateway)

waxum is a Rust REST API gateway for WhatsApp running on the homelab phone
(see setup-motg8power). One process hosts several sessions; each session is a
WhatsApp linked device (QR or phone code) or a Meta Cloud API connection.

## Access

- Base URL: `http://waxum.home.arpa` - every API route under `/api/v1`
- Dashboard: `http://waxum.home.arpa/`
- Swagger UI: `http://waxum.home.arpa/swagger-ui`
- OpenAPI spec: `GET /api-docs/openapi.json` (auth required, 245 paths)
- Auth header: `Authorization: Bearer <token>` - the superadmin token is in
  `WAXUM_SUPERADMIN_TOKEN` (`.env` / `~/.credentials`)

## Typical flow

```sh
TOKEN="$WAXUM_SUPERADMIN_TOKEN"
BASE=http://waxum.home.arpa/api/v1

# 1. create a session
curl -s -X POST "$BASE/sessions" -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d '{"name":"home"}'

# 2. pair it as a linked device (phone code; QR is in /status)
curl -s -X POST "$BASE/sessions/<id>/pair" -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d '{"phone_number":"5511999999999"}'

# 3. wait until connected
curl -s "$BASE/sessions/<id>/connect/wait" -H "Authorization: Bearer $TOKEN"

# 4. send a text
curl -s -X POST "$BASE/sessions/<id>/messages/text" -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"to":"5511999999999@s.whatsapp.net","text":"hello"}'
```

## Sessions

- `GET/POST /api/v1/sessions` (create body: `id`, `name`, `device`, `reuse`, `webhook`)
- `GET/DELETE /api/v1/sessions/{id}`
- `POST /api/v1/sessions/{id}/pair` - body: `phone_number` (pair code instead of QR)
- `GET /api/v1/sessions/{id}/status`
- `POST /api/v1/sessions/{id}/connect`, `GET /api/v1/sessions/{id}/connect/wait`

## Messages

All scoped to a session: `/api/v1/sessions/{id}/messages/...`

- text: `POST /text` - required `to`, `text`; optional `reply_to`, `mentions`,
  `link_preview`, `send_at`
- media: `/image`, `/video`, `/audio`, `/document`, `/sticker`
- more: `/location`, `/contact`, `/poll`, `/buttons`, `/list`, `/interactive`,
  `/react`, `/edit`, `/revoke`, `/forward`, `/pin`, `/read`
- read history: `GET /api/v1/sessions/{id}/messages`,
  `/messages/chat/{chat_jid}`, `/store/chats/{jid}/messages`
- search: `GET /api/v1/sessions/{id}/messages/search` or `/api/v1/messages/search`

JIDs: `5511999999999@s.whatsapp.net` (person), `...@g.us` (group).

## Webhooks

- `GET/POST /api/v1/sessions/{id}/webhooks`
- `DELETE /api/v1/sessions/{id}/webhooks/{webhook_id}`,
  `POST /api/v1/sessions/{id}/webhooks/{webhook_id}/enable`
- dead-letter queue: `GET .../webhooks/dlq`, replay `POST .../dlq/{entry_id}/replay`

## Known API quirks (learned the hard way)

- `GET /api/v1/sessions` can report a **stale** status (e.g. `waiting_for_qr`
  while the session is actually paired). Use
  `GET /api/v1/sessions/{id}/status` for the live state - it returns
  `status`, `is_logged_in`, `socket_alive`.
- Own number/JID: `GET /api/v1/sessions/{id}/device` returns
  `phone_number` **with a device suffix**, e.g. `5511999999999:33@s.whatsapp.net`.
  Strip the `:<device>` part before using it as `to`.
- `POST .../messages/text` answers with `to` as a LID (`2073...@lid`) instead
  of the number you sent - normal, WhatsApp resolves numbers internally.
- `send_message`-style tools elsewhere take `message`; waxum's API field is
  `text`.

## Notes

- The service runs on the phone from `/data/adb/waxum` (binary, `.env`,
  SQLite DB, WhatsApp session files). Do not edit or delete those by hand.
- Pairing a personal WhatsApp account is unofficial-client territory - use a
  spare number if you care about ban risk.

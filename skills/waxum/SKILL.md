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
- media: `/image`, `/video`, `/audio`, `/document`, `/sticker` (see **Sending media** below)
- more: `/location`, `/contact`, `/poll`, `/buttons`, `/list`, `/interactive`,
  `/react`, `/edit`, `/revoke`, `/forward`, `/pin`, `/read`
- read history: `GET /api/v1/sessions/{id}/messages`,
  `/messages/chat/{chat_jid}`, `/store/chats/{jid}/messages`
- search: `GET /api/v1/sessions/{id}/messages/search` or `/api/v1/messages/search`

JIDs: `5511999999999@s.whatsapp.net` (person), `...@g.us` (group).

## Sending media (correct call shapes)

Media fields (`document`, `image`, `video`, `audio`, `sticker`) accept either:

- inline bytes: `{"data": "<base64>", "mimetype": "application/pdf"}` - the
  message routes keep axum's **2 MB** default body limit, so this is only good
  for roughly 1.4 MB of raw file; or
- `{"url": "https://..."}` - waxum fetches it server-side through its SSRF
  guard: public http/https only. LAN/private/localhost URLs are rejected.

`POST /sessions/{id}/media/upload` (multipart: `file`, optional `media_type` /
`mimetype`; 100 MB limit) returns `url`, `direct_path`, `media_key`,
`file_sha256`, `file_enc_sha256`, `file_length`, `mimetype`. It is meant to be
passed back as the media field for a zero-copy send.

> **Do not pass the upload response to a send endpoint (whatsapp_web).**
> `MediaData` is an untagged enum with `Url` first, so the upload response
> always deserializes as `Url` and waxum re-fetches the WhatsApp CDN `url` -
> you end up sending the *encrypted blob*, which arrives but is corrupt (an APK
> that cannot be installed, a PDF that will not open). The backend also rejects
> genuine pre-uploaded pointers with "Pre-uploaded media not supported in this
> context". Until waxum fixes pre-uploaded media, send small files inline as
> base64, and for large local files use another channel (LocalSend, adb, a
> public URL) instead.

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

---
name: telegram
description: Use the Telegram MCP server - send and read Telegram messages, inspect chats and search history across one or more connected accounts (personal account and/or bot).
---

# Telegram (MCP)

The `telegram` MCP server exposes one or more Telegram accounts as MCP tools. The server URL, transport and token are configured in the MCP client (for OpenCode: `mcp.servers.telegram` in `opencode.json`).

## Accounts (personal account and bot)

One server can host several accounts at once - typically a personal user account and a bot - each with a label:

- Labels come from the session env vars (`TELEGRAM_SESSION_STRING_<LABEL>`); the unsuffixed session is labelled `default`.
- Client-side settings are env vars too: `TELEGRAM_MCP_URL` (server endpoint) and `TELEGRAM_MCP_HTTP_TOKEN` (bearer token). On a developer machine they are usually exported from `~/.credentials`, so the same names work in the shell and in scripts - never hardcode the URL, token or labels in shared docs.
- `list_accounts` shows every label with its username/phone and connection status. Call it first when you are unsure what exists; the env var suffixes are hints, not guarantees.
- Chat-scoped tools accept `account="<label>"` (the exact label from `list_accounts`):
  - **Read tools without `account`** fan out to all accounts and prefix each result with `[label]`.
  - **Write tools without `account`** (sending, editing, marking read) error out in multi-account mode - always pass `account` explicitly.
- Same `chat_id`, different powers: a user account sees every chat the person can see; a bot only sees chats that were started with it or where it was added, and cannot start a chat - the human must message the bot first. Pass chat IDs back exactly as the tools return them (marked IDs).

## Common tasks

- **Send a message**: `send_message` with `chat_id` and `message` (not `text`).
- **Read messages**: `list_messages`, `get_messages_after_batch`, `search_public_posts`, `mark_messages_read`.
- **Chats and groups**: `list_topics`, `get_community_chats`, `list_communities`, `forward_messages`.
- **Media**: `send_voice`, `send_gif`, `send_sticker`, `send_contact`, `get_media_info`.
- **Events**: `enable_incoming_feed`, `incoming_feed_status`, `wait_for_new_message`, `wait_for_events`.

## Sending a message to the owner

The chat id is personal data, not a secret - keep it in the local `.env`
(`TELEGRAM_CHAT_ID`) or read it from the incoming feed, never hardcode it in a
shared skill or repo. Then:

```
send_message(chat_id=<from .env or feed>, message="...")
```

## Finding a chat id

Bots cannot list chats (`list_chats` errors for bot accounts) and cannot start
a chat - the human must message the bot first. A user account can list its
chats directly. Then:

1. call `enable_incoming_feed`
2. read `~/.local/state/telegram-mcp/incoming_feed.jsonl` - each line has
   `chat_id`, `name` and `username`
3. use that `chat_id` with `send_message` (and the right `account` label)

## Gotchas

- `send_message` requires `chat_id` + `message`.
- `chat_id` accepts a numeric id or `@username` (if it resolves).
- Bots only see chats that were started with them; a user account sees all.
- In multi-account mode, a missing `account` on a write tool is an error, not
  a default.
- Do not hardcode account labels in shared docs - read them from
  `list_accounts`.

Setup, serving and boot details live in
[setup-motg8power/docs/telegram-mcp.md](https://github.com/rodvieirasilva/setup-motg8power/blob/main/docs/telegram-mcp.md).

---
name: telegram
description: Use the Telegram MCP server - send and read Telegram messages, inspect chats and search history for the connected account or bot.
---

# Telegram (MCP)

The `telegram` MCP server exposes a Telegram account or bot as MCP tools. The server URL, transport and token are configured in the MCP client (for OpenCode: `mcp.servers.telegram` in `opencode.json`).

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
a chat - the human must message the bot first. Then:

1. call `enable_incoming_feed`
2. read `~/.local/state/telegram-mcp/incoming_feed.jsonl` - each line has
   `chat_id`, `name` and `username`
3. use that `chat_id` with `send_message`

## Gotchas

- `send_message` requires `chat_id` + `message`.
- `chat_id` accepts a numeric id or `@username` (if it resolves).
- Bots only see chats that were started with them; a user account sees all.

Setup, serving and boot details live in
[setup-motg8power/docs/telegram-mcp.md](https://github.com/rodvieirasilva/setup-motg8power/blob/main/docs/telegram-mcp.md).

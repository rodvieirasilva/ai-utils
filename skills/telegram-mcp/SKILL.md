---
name: telegram-mcp
description: Set up and use a Telegram MCP server (chigwell/telegram-mcp) on a homelab host or Android/Termux phone, and connect it to MCP clients such as OpenCode and Antigravity.
---

# Telegram MCP

[telegram-mcp](https://github.com/chigwell/telegram-mcp) exposes a Telegram account or bot to MCP clients through Telethon. Transports: stdio (default), Streamable HTTP (`/mcp`) and legacy SSE (`/sse`).

## Credentials

1. Create an app at <https://my.telegram.org/apps> -> `TELEGRAM_API_ID` and `TELEGRAM_API_HASH`.
2. Bot accounts: talk to [@BotFather](https://t.me/BotFather), `/newbot` -> `TELEGRAM_BOT_TOKEN` and the bot username.

Store them in a local `.env` - never commit them.

## Install (Termux / Android or any Linux)

```sh
pkg install -y python git            # Termux; plus rust, libjpeg-turbo, libwebp,
                                    # freetype, littlecms, zlib, pkg-config if
                                    # building native deps from source
git clone https://github.com/chigwell/telegram-mcp.git
cd telegram-mcp
uv sync --python /data/data/com.termux/files/usr/bin/python3   # Termux
# uv sync                                                     # regular Linux
cp .env.example .env                # then fill API id/hash
```

Termux gotchas:

- `uv` may try to download its own CPython - always pass `--python $PREFIX/bin/python3`.
- Rust dependencies (`rpds-py`, `pydantic-core`, ...) need `ANDROID_API_LEVEL=30` (Android 11) when built from source.

## Bot session

The bundled `telegram-mcp-generate-session` is built for user accounts; bot tokens fail in its phone-code flow. Create the session with Telethon instead:

```python
import asyncio, os
from telethon import TelegramClient
from telethon.sessions import StringSession

async def main():
    client = TelegramClient(StringSession(), int(os.environ["TELEGRAM_API_ID"]),
                            os.environ["TELEGRAM_API_HASH"])
    await client.connect()
    try:
        await client.sign_in(bot_token=os.environ["TELEGRAM_BOT_TOKEN"])
        print(client.session.save())
    finally:
        await client.disconnect()

asyncio.run(main())
```

Put the printed value in `.env` as `TELEGRAM_SESSION_STRING` (a secret).

## Serve over HTTP

```sh
uv run telegram-mcp --transport http     # http://127.0.0.1:8765/mcp
```

Useful settings in `.env`:

```sh
TELEGRAM_MCP_HTTP_TOKEN=<secret>            # clients send: Authorization: Bearer <secret>
MCP_ALLOWED_HOSTS=telegram.home.arpa,192.168.15.188,localhost,127.0.0.1
```

Behind a reverse proxy (Caddy example):

```caddyfile
telegram.home.arpa {
    reverse_proxy 127.0.0.1:8765
}
```

## Connect clients

```sh
# OpenCode (replaces the entry by name, other MCP servers untouched)
opencode mcp add telegram --global --url http://telegram.home.arpa/mcp \
  --header "Authorization=Bearer <secret>"

# Antigravity (agy)
agy mcp add --header "Authorization: Bearer <secret>" telegram http://telegram.home.arpa/mcp
```

Both commands are add-or-replace - running them again never duplicates the entry. `scripts/install-mcp-telegram.sh` in this repo does both at once.

## Find your chat id

Bots cannot list chats or message a user first. Message the bot in Telegram, then:

- enable the incoming feed (`enable_incoming_feed` MCP tool), and
- read `~/.local/state/telegram-mcp/incoming_feed.jsonl` - each line has `chat_id`, `name` and `username`.

After that, `send_message` with `chat_id` and `message` works.

## Verify

```sh
opencode mcp list      # telegram  connected
agy mcp list           # telegram  http  enabled
```

A full reference setup on a rooted Moto G8 Power lives in
[setup-motg8power](https://github.com/rodvieirasilva/setup-motg8power).

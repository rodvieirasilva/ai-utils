---
name: motog8power
description: Operate and debug the Moto G8 Power homelab phone (setup-motog8power) - Caddy and DNS for *.local.arpa plus Tailscale custom ports, process-compose dependencies and readiness probes, PicoClaw/Waxum WhatsApp bridge debugging, and offloading heavy commands to the Asus host over SSH.
---

# Moto G8 Power homelab operations

Use this skill when working on the Moto G8 Power server and its services:
`setup-motog8power` (this repo), the phone's Caddy/AdGuard/process-compose
stack, PicoClaw, Waxum, Glance, or the `setup-asus` host integration.

## Repositories and runtime paths

| Where | What |
| --- | --- |
| `~/dev/setup-motog8power` | Phone provisioning: `caddy/Caddyfile`, `dns-rewrites.conf`, `process-compose/process-compose.yaml`, `picoclaw/AGENT.md`, installers in `scripts/install/`, helpers in `scripts/phone/`, docs in `docs/` |
| `~/dev/setup-asus` | Asus laptop provisioning; `setup-asus.sh` step `5.10b` authorizes the phone's PicoClaw SSH key |
| `~/dev/ai-utils` | Shared skills (this one), installed into agents by `scripts/install-skills.sh` |
| Phone runtime | `/data/adb/{caddy,adguardhome,process-compose,glance,waxum,picoclaw}`; process-compose is `/data/adb/process-compose/process-compose` on port `9001` |
| Asus SSH alias | `ssh asus` -> user `rvs`, home `/home/rvs`; scratch dir `~/dev/tmp` (`/home/rvs/dev/tmp`) |

Phone access in this repo is over adb (`.env`: `MOTOG8POWER_IP`,
`MOTOG8POWER_ADB_PORT`), via helpers in `scripts/lib.sh` (`connect`, `adb_root`,
`adb_dev`, `pc_running`, `pc_restart`). Local secrets live outside git in
`.env`, `~/.credentials`, `ssh.local/`, and `picoclaw/config.local.json`.

## Two address families

Every phone service answers on two address families:

1. **`<service>.local.arpa`** (HTTP)
   - `:80` reverse-proxies to the service on the phone (or to the upstream it
     proxies).
   - `:443` uses `tls internal` and redirects to plain HTTP with
     `redir http://{host}{uri} 302`. Use the request host placeholder, never
     an IP. `200` is not a redirect; use a `3xx` status.
   - `local.arpa` and `*.local.arpa` are resolved by AdGuard Home to
     `MOTOG8POWER_IP` (`dns-rewrites.conf`). Legacy `home.arpa` / `.local`
     names are kept as aliases so existing links keep working.

2. **`motog8power.bicolor-goanna.ts.net:<port>`** (HTTPS only)
   - The Tailscale certificate is valid for the node name only, so each
     service gets its own port (`9443`-`9461`; see the mapping at the top of
     `caddy/Caddyfile`).
   - Port `443` is an explicit `404` dead end.
   - LAN clients get the node name via a DNS rewrite; tailnet clients use
     MagicDNS.

Quick verification from the host:

```sh
IP="$MOTOG8POWER_IP"
curl -s -o /dev/null -w '%{http_code}\n' --resolve "dns.local.arpa:80:$IP" http://dns.local.arpa/
curl -sk -o /dev/null -D - --resolve "dns.local.arpa:443:$IP" https://dns.local.arpa/test | grep -i '^location:'
# expected location: http://dns.local.arpa/test
```

Caddy edits go in `caddy/Caddyfile`; deploy with
`./scripts/install/install-caddy.sh --config-only` (validates and restarts
through process-compose) and DNS with `mise run dns-config` (syncs
`dns-rewrites.conf` through the AdGuard API).

## process-compose: dependencies and readiness

- The supervisor runs every long-lived service; boot scripts under
  `/data/adb/service.d/` are only for process-compose itself and recovery SSH.
- Add dependencies with:
  ```yaml
  depends_on:
    ai-memory:
      condition: process_healthy
  ```
  Current PicoClaw graph: `picoclaw` waits for `ai-memory`, `dagu`,
  `telegram-mcp`, `process-compose-webui` and `waxum`; `picoclaw-launcher`
  waits for `picoclaw`.
- **`http_get` readiness probes only accept status codes below 400.**
  `status_code: 401` is silently reset to `200` by process-compose v1.130.0
  validation. For an endpoint that answers `401`, use an `exec` probe:
  ```yaml
  readiness_probe:
    exec:
      command: "curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://127.0.0.1:8765/mcp | grep -qx 401"
  ```
- Check real state with the API instead of guessing:
  ```sh
  adb forward tcp:9001 tcp:9001
  curl -s http://127.0.0.1:9001/processes # status, is_ready, restarts, pid
  adb forward --remove tcp:9001
  ```
- `process-compose project update -f ... -p 9001` applies config changes to a
  running instance, but it does **not** reliably start newly unblocked
  `depends_on` processes. For dependency changes, verify with the API and do a
  full supervisor restart if needed.
- For PicoClaw restarts, stop `picoclaw-launcher` first, restart/start
  `picoclaw`, wait until ready, then start the launcher. Otherwise the
  launcher can auto-spawn a gateway outside process-compose.

## PicoClaw + Waxum debugging runbook

Processes and ports:

| Service | Address | Health / notes |
| --- | --- | --- |
| `picoclaw` | `127.0.0.1:18790` | `/health`, `/ready`, `POST /reload`; logs in `/data/adb/picoclaw/.picoclaw/logs/gateway.log` |
| `picoclaw-launcher` | `0.0.0.0:18800` | Web UI `/launcher-login`; logs in `.picoclaw/logs/launcher.log` |
| `waxum` | `0.0.0.0:3451` | `/health`, `/` -> `303`; API `/api/v1` |

Steps when PicoClaw does not answer:

1. Check processes and ports: `ps -A | grep -E 'picoclaw|waxum'`,
   `ss -tlnp | grep -E ':(18790|18800|3451) '`.
2. Check `process-compose.log` for the service. Under process-compose,
   `/data/adb/waxum/waxum.log` and `/data/adb/picoclaw/gateway.log` are often
   stale; the live output is
   `/data/adb/process-compose/logs/process-compose.log` (search
   `"process":"picoclaw"` / `"process":"waxum"`).
3. Check `gateway.log` for `Processing message from ...`. If a WhatsApp message
   exists in Waxum's DB but there is no `Processing message`, it never reached
   PicoClaw's channel.
4. For an own-account WhatsApp message (`direction='out'` in Waxum's
   `messages` table), Waxum must be the patched fork build. Verify:
   ```sh
   grep -aoE 'BRIDGE_[A-Z_]+' /data/adb/waxum/waxum | sort -u
   # expects BRIDGE_INCLUDE_OWN_MESSAGES, BRIDGE_OWN_PREFIXES,
   # BRIDGE_IGNORE_PREFIXES, BRIDGE_IGNORE_REPLIES, BRIDGE_STRIP_DEVICE
   ```
   The official upstream Android artifact silently drops own messages.
   `/data/adb/waxum/.env` must contain `BRIDGE_INCLUDE_OWN_MESSAGES=1`,
   `BRIDGE_OWN_PREFIXES=@bot,/bot,@pico,/pico`, `BRIDGE_STRIP_DEVICE=1`.
   The on-phone updater (`scripts/phone/update-all.sh`) must point at the
   patched fork `rodvieirasilva/waxum`, not `imtaqin/waxum`.
5. To test the Pico Protocol without the browser: connect to
   `ws://127.0.0.1:18790/pico/ws?session_id=debug-...` with the
   `Sec-WebSocket-Protocol: token.<pico token>` header (token in
   `/data/adb/picoclaw/.picoclaw/.security.yml`), then send:
   ```json
   {"type":"message.send","id":"debug-1","payload":{"content":"Responda apenas: pico ok","media":[]}}
   ```
   A working gateway returns `typing.start`, `message.create` and
   `typing.stop`, and logs `Processing message from pico:pico-user: ...`.
6. Clean up any temporary test session files afterwards.

### Typing indicators

PicoClaw 0.3.1 implements typing only for channels with `StartTyping`
(`TypingCapable`): Telegram, Discord, IRC, LINE, Matrix, QQ, Weixin and the
Pico WebSocket protocol. The WhatsApp channel does **not** implement it, and
Waxum's bridge protocol only handles `{"type":"message", ...}` frames.
Waxum does have a partial workaround: `AUTO_PRESENCE_ON_SEND=1` plus
`AUTO_PRESENCE_DELAY_MS` (default 1200 ms, max 10000 ms) displays composing
immediately before sending, but not while the model is generating.

## Offloading heavy work to Asus

The phone has limited CPU/RAM/storage. PicoClaw runs on the phone, but heavy
commands should run on Asus with:

```sh
ssh asus '<command>'
```

PicoClaw's exec deny list blocks the pattern `\bssh\b.*@` (i.e.
`ssh user@host`). Always use the configured alias `ssh asus`, and keep
`^ssh asus(\s|$)` in `tools.exec.custom_allow_patterns` in
`/data/adb/picoclaw/.picoclaw/config.json` so commands containing `@` still
work. Config changes require restarting/reloading PicoClaw.

Key setup:

- Key pair: `/data/adb/picoclaw/.ssh/id_ed25519` and Termux
  `~/.ssh/id_ed25519`; public key in Asus `~/.ssh/authorized_keys`
  (`picoclaw@motog8power`).
- Client config (same on root/PicoClaw and Termux): `Host asus` ->
  `HostName 192.168.15.8`, `User rvs`, `Port 22`, `IdentityFile` under
  Termux `~/.ssh/`.
- Workspace policy: `/data/adb/picoclaw/.picoclaw/workspace/AGENT.md`
  deployed from `picoclaw/AGENT.md` in `setup-motog8power`.
- Repo deploy: `mise run picoclaw-install`
  (`scripts/install/install-picoclaw.sh`).
- Local copies of the SSH config and key pair are gitignored under
  `ssh.local/` in both `setup-motog8power` and `setup-asus`; the live
  PicoClaw config snapshot is gitignored at `picoclaw/config.local.json`.
  Never commit them.
- Scratch files on Asus go under `~/dev/tmp` (`/home/rvs/dev/tmp`), never
  `/tmp` and never the phone's storage.
- Asus has `yt-dlp`, `ffmpeg`, `ffprobe`, `tesseract`, `python3`, `git`,
  `cargo`, `go`, `node`, `npm`, `ssh`, `scp`, `tmux`.
- Keep phone-only work on the phone: Android/Magisk, Termux, `/data/adb`,
  AdGuard Home, Caddy, Waxum and PicoClaw itself.
- If heavy tools were installed on the phone by accident, remove them from
  Termux (`pkg uninstall -y <pkg>`, then `apt autoremove -y` for orphans)
  and verify `$PREFIX/bin/<tool>` is gone; do not install media/download
  stacks on the phone.

## Glance dashboard

`glance/glance.yml` is static YAML. Glance has no built-in way to detect the
request origin and rewrite bookmark/monitor links per visitor. To switch links
between `http://*.local.arpa` and `https://motog8power.bicolor-goanna.ts.net:<port>`
based on how the page was opened, use client-side JavaScript in
`document.head` or serve a separate config; server-side monitor checks always
use the configured URLs.

## Repository workflow

1. Edit tracked config in `~/dev/setup-motog8power` (never edit only on the
   phone). For Asus-side authorization, edit `~/dev/setup-asus/setup-asus.sh`
   and keep real keys under gitignored `ssh.local/`.
2. Validate locally:
   - `cd ~/dev/setup-motog8power && mise run lint`
   - `cd ~/dev/setup-asus && ./tests/test_setup.sh`
   - `cd ~/dev/ai-utils && mise run test`
3. Deploy with the matching task (`mise run caddy-install`,
   `mise run dns-config`, `mise run picoclaw-install`, or restart
   process-compose for YAML dependency changes).
4. Verify on the phone with actual requests/logs before calling it done.
5. Never commit secrets, tokens, real chat IDs, phone numbers, or private
   keys. Use `git check-ignore -v <file>` to confirm local files are ignored.

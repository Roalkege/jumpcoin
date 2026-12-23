# Jumpcoin Docker

Single-container deployment of the Jumpcoin Qt wallet, accessible from any
modern browser through **noVNC**. The Qt wallet contains the full node and
serves RPC itself; no separate `jumpcoind` is running.

## Architecture

```
   Browser  ──HTTP/WS──▶  noVNC (:6080)
                              │
                              ▼
                         websockify
                              │
                              ▼
                         x11vnc (:5900)
                              │
                              ▼
   Xvfb (:99) ◀── openbox  ◀── jumpcoin-qt (node, wallet, RPC :31240)
                                   │
                                   ▼
                                P2P (:31242)
```

Everything is supervised by `supervisord` and runs as the unprivileged
`jumpcoin` user.

## Quick start

```bash
# 1. Build the image (compiles the pinned official Jumpcoin release)
docker compose build

# 2. Start in the background
docker compose up -d

# 3. Open the wallet in your browser
xdg-open http://localhost:6080/vnc.html      # Linux
open      http://localhost:6080/vnc.html      # macOS
start     http://localhost:6080/vnc.html      # Windows
```

Click **Connect** on the noVNC page. The full Qt wallet UI is rendered inside
the page.

## Ports

| Port  | Purpose                          | Default binding |
| ----- | -------------------------------- | --------------- |
| 6080  | noVNC web UI                     | `0.0.0.0`       |
| 5900  | Raw VNC (e.g. TigerVNC, Remmina) | `0.0.0.0`       |
| 31240 | `jumpcoind` RPC                  | `127.0.0.1`     |
| 31242 | `jumpcoind` P2P                  | `127.0.0.1`     |

Adjust the bindings in `docker-compose.yml` to taste. To expose RPC/P2P on
your LAN, change `127.0.0.1:` to your host IP or remove the prefix.

## Persistence

Blockchain, wallet and config live in the named volume `jumpcoin-data` which
is mounted at `/home/jumpcoin/.jumpcoin` inside the container. To back up:

```bash
docker run --rm -v jumpcoin-data:/data -v "$PWD":/backup \
    ubuntu tar czf /backup/jumpcoin-data.tgz -C /data .
```

To start over from scratch: `docker volume rm jumpcoin-data`.

## Configuration

All knobs live as environment variables in `docker-compose.yml`:

| Variable           | Default       | Notes                                     |
| ------------------ | ------------- | ----------------------------------------- |
| `RPC_USER`         | `jumpcoin`    | RPC user                                  |
| `RPC_PASSWORD`     | `jumpcoin`    | **Change me** before going public         |
| `RPC_PORT`         | `31240`       |                                           |
| `P2P_PORT`         | `31242`       |                                           |
| `RPC_EXPOSE`       | `false`       | `true` makes RPC reachable from outside; refused with the default password |
| `WALLET_RPCALLOWIP`| `127.0.0.1`   | CIDR list                                 |
| `VNC_PORT`         | `5900`        |                                           |
| `NOVNC_PORT`       | `6080`        |                                           |
| `DISPLAY_WIDTH`    | `1280`        |                                           |
| `DISPLAY_HEIGHT`   | `800`         |                                           |
| `DISPLAY_DEPTH`    | `24`          |                                           |
| `VNC_PASSWORD`     | _(unset)_     | Set to require VNC auth                   |
| `DAEMON_ARGS`      | _(unset)_     | Extra wallet options, applied on every start |
| `TOR_BOOTSTRAP_ENABLED` | `true`   | Add bundled Tor v3 bootstrap peers        |
| `CLEARNET_BOOTSTRAP_ENABLED` | `true` | Add bundled clearnet bootstrap peers   |

The generated `jumpcoin.conf` is written once on first start. If you want
to start over, mount your own `jumpcoin.conf` into
`/home/jumpcoin/.jumpcoin/jumpcoin.conf` and the entrypoint will leave it
alone.

## CLI access to the running daemon

```bash
docker exec -it jumpcoin-qt \
    jumpcoin-cli -conf=/home/jumpcoin/.jumpcoin/jumpcoin.conf getblockchaininfo
```

## File layout

```
Dockerfile                - multi-stage build (compile + runtime)
docker-compose.yml        - service definition, volumes, port mappings
docker/entrypoint.sh      - generates jumpcoin.conf + VNC password, execs supervisord
docker/supervisord.conf   - process tree (xvfb, openbox, vnc, novnc, daemon, qt)
docker/menu.xml           - right-click menu for openbox
.dockerignore             - keeps the build context small
```

## Jumpcoin version

The source is not taken from this repository.  The build fetches the official
one at a fixed commit.  To upgrade, change both values in the `Dockerfile`:

```dockerfile
ARG JUMPCOIN_VERSION=v28.4.2-beta4
ARG JUMPCOIN_COMMIT=d2475a8653517f69babbf6d991e2e87ea82b99d0
```

`git ls-remote https://github.com/Jumperbillijumper/jumpcoin.git` lists the
commit for each tag (for annotated tags use the line ending in `^{}`).

Fixes that upstream has not merged yet are in `docker/patches/` and applied on
top of that commit:

| Patch | Upstream PR |
|---|---|
| `0001-headers-sync-abort.patch` | [#13](https://github.com/Jumperbillijumper/jumpcoin/pull/13) |
| `0002-relay-fee.patch` | [#14](https://github.com/Jumperbillijumper/jumpcoin/pull/14) |

The build stops if a patch no longer applies.  Delete a patch once the pinned
commit contains it.

## Why build Berkeley DB from source?

Wallets created by Jumpcoin 13.x use Berkeley DB 6.2.  Ubuntu only ships 5.3,
and the official v28 binaries contain no BDB at all.  Linking 6.2.32 statically
lets this image open an existing `wallet.dat` without migrating it.

## Logs

`supervisord` writes per-process logs into `/var/log/supervisor/`:

```bash
docker exec jumpcoin-qt tail -f /var/log/supervisor/jumpcoin-qt.log
```

Or stream them all:

```bash
docker logs -f jumpcoin-qt
```

## Image size & build time

- Cold build: ~10-20 min on a 4-core machine (compiles Qt-wallet from source)
- Image size: ~1.3 GB (Ubuntu 24.04 + Qt5 + x11vnc + noVNC)
- Re-builds are fast: only the `COPY . .` layer changes when you touch
  source files

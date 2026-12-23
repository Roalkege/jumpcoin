# Changelog

All notable changes to the Jumpcoin Docker image are documented in this
file.  The format follows [Keep a Changelog](https://keepachangelog.com/),
and this project adheres to [Semantic Versioning](https://semver.org/).

> **Image tags:** `X.Y.Z` is the standard image (no Tor);
> `tor` is the static alias for the latest Tor-variant build
> (a single tag, not one per semver).

---

## [Unreleased]

### Changed

- **Jumpcoin v28.4.2-beta4** (`Dockerfile`): build the official upstream
  source at a pinned commit instead of the 13.2.0 tree in this repository.
  The local Tor v3 patch is no longer needed; upstream supports v3 natively.
- **Ubuntu 24.04** base image; Tor now comes from the `noble` repository.
- Berkeley DB 6.2.32 stays linked in, so a 13.x `wallet.dat` opens without
  migration.
- Pre-release tags publish `:beta` / `:beta-tor` and no longer move `:tor`.
- `DAEMON_ARGS` are passed on every start instead of being written to
  `jumpcoin.conf` once.
- RPC only listens inside the container unless `RPC_EXPOSE=true`, which is
  refused with the default password.
- Compose uses the `:beta-tor` image name and no longer mounts `peers.dat`,
  which prevented the wallet from saving learned peers.

### Removed

- **13.2.0 source tree** (`src/`, `depends/`, `doc/`, `qa/` and the related
  build files): the image is built from the official repository, so nothing
  used it any more.

### Added

- **Automatic 13.x data directory upgrade** (`docker/entrypoint.sh`): move the
  incompatible chain data to `pre-v28-backup-<timestamp>/` and copy the wallet,
  config and onion key there.  The blockchain is downloaded again.

### Fixed

- **Header sync restarts** (`docker/patches/0001-headers-sync-abort.patch`): a
  new block announced during the initial sync no longer aborts it.
- **Relay fee** (`docker/patches/0002-relay-fee.patch`): use the 13.2 minimum of
  0.0001 JUMP/kB again, so transactions from 13.2 wallets are relayed and
  included in blocks.
- **Unclean wallet shutdown** (`docker/supervisord.conf`, `docker-compose.yml`):
  allow up to 150 seconds for flushing instead of killing the wallet after 10.
- Bare options such as `noonion` in an existing config become `noonion=1`, as
  v28 requires.
- Switching to `onlynet=onion` removes the bundled clearnet peers.
- The desktop shortcut starts a stopped wallet again, and the health check
  notices a stopped wallet; both used to match their own process.
- The entrypoint no longer writes as root to paths the wallet user controls;
  supervisord files moved to `/run/supervisor` and `/var/log/supervisor`.
- Stop writing `fallbackfee`, which v28 does not know.

---

## [1.0.10] - 2026-07-18

### Added

- **Automatic Tor v3 peer bootstrap** (`docker/entrypoint.sh`,
  `docker/tor-bootstrap-peers.txt`): Tor images add the maintained server
  bootstrap address to both new and existing `jumpcoin.conf` files.  Set
  `TOR_BOOTSTRAP_ENABLED=false` to opt out.
- **24/7 clearnet bootstrap** (`docker/clearnet-bootstrap-peers.txt`): standard
  and mixed-network nodes add `explorer.jumpcoin.net:31242`, verified with a
  live Jumpcoin 13.2.0 handshake.  Strict `onlynet=onion` nodes skip it.

---

## [1.0.9] - 2026-07-18

### Added

- **Persistent Tor v3 onion service** (`src/torcontrol.cpp`): the Tor image now
  requests an `ED25519-V3` service, stores its identity in
  `onion_v3_private_key`, and logs the stable 56-character bootstrap address.
- **Tor-aware wallet start guard** (`docker/start-jumpcoin-qt.sh`): wait for
  the Tor control cookie before starting the wallet to avoid a startup race.

### Fixed

- **Automatic onion service creation** (`Dockerfile`, `docker/torrc`): grant
  the unprivileged wallet process group-readable access to Tor's control cookie
  and data directory, allowing SAFECOOKIE authentication after every restart.
- **Tor-only Compose configuration** (`docker-compose.yml`): build and run the
  Tor variant with IPv4 and IPv6 peer networks disabled.

### Changed

- **Faster release builds** (`.github/workflows/docker.yml`): build the standard
  and Tor images on one runner so the expensive Berkeley DB and Jumpcoin
  compilation stage is reused. Remove unnecessary QEMU setup and share the
  standard cache with the Tor build.
- Exclude CI, agent, translation-service, and deployment metadata from the
  Docker build context so unrelated changes do not invalidate builder layers.

---

## [1.0.8] - 2026-07-13

### Fixed

- **Tor bootstrap on the `:tor` image** (`Dockerfile`): install Tor from the
  signed official Tor Project package repository instead of Ubuntu 22.04's
  unsupported Tor 0.4.6.10 package.  The image now receives the supported Tor
  client and current directory metadata needed to bootstrap and establish
  proxied Jumpcoin peer connections.

---

## [1.0.7] - 2026-06-20

### Fixed

- **noVNC clipboard paste** (`Dockerfile`, `docker/supervisord.conf`,
  `docker/start-vnc.sh`): replaced the TigerVNC scraping server with
  `x11vnc` for the existing Xvfb display and added `autocutsel` so text
  entered in the noVNC clipboard panel can be pasted into the Qt wallet.
- **Standard image supervisor status** (`docker/entrypoint.sh`): remove the
  Tor supervisor block when Tor is not installed so the non-Tor image reports
  only real runtime services.

---

## [1.0.6] - 2026-06-11

### Changed

- **Unraid CA template: Branch selector** (`templates/jumpcoin-qt.xml`): added
  `<Branch>` elements so Community Applications shows a "Choose A Branch To
  Install" dialog — users can now pick `:latest` (standard, no Tor) or `:tor`
  (bundled Tor daemon) at install time without needing a separate template.
- **Unraid CA template: new variables** (`templates/jumpcoin-qt.xml`): added
  `RPC_USER`, `DISPLAY_WIDTH`, and `DISPLAY_HEIGHT` as Advanced config entries.
- Removed redundant `templates/jumpcoin-qt-tor.xml` (superseded by the branch
  selector in the main template).

---

## [1.0.5] - 2026-06-09

### Fixed

- **`x0vncserver` aborted with "unrecognized option"** (`docker/supervisord.conf`):
  the `-permitclipboard` flag that was added in v1.0.4 is only valid for
  `vncserver(1)` (display-creation mode), **not** for `x0vncserver`, which
  attaches to an already-running X display.  The flag made `x0vncserver`
  exit immediately, taking the VNC port down with it and breaking noVNC
  connectivity.  `-permitclipboard` has been removed; `-SendCutText`,
  `-AcceptCutText`, and `-SetPrimary` remain in place because those are
  valid `x0vncserver` options that actually enable clipboard relay.

---

## [1.0.2] - 2026-06-09

### Changed

- **Image tag scheme simplified** (`.github/workflows/docker.yml`): the Tor
  variant now publishes a single static `:tor` tag (instead of one
  `:X.Y.Z-tor` tag per semver).  The standard variant keeps
  `:X.Y.Z` and the SHA tag.  Less tag noise in the
  registry, same per-image `org.opencontainers.image.version` for
  traceability.

---

---

## [1.0.1] - 2026-06-09

Patch release that ships the bugfixes which accumulated between
the v1.0.0 tag and the first successful GHCR image build.  No
API / image-contract changes: the standard and Tor tags still
behave the same to the user.

### Added

- **Automatic Tor proxy for `:tor` image** (`docker/entrypoint.sh`): the
  entrypoint now detects whether `/usr/bin/tor` is present and automatically
  writes `proxy=127.0.0.1:9050` into `jumpcoin.conf` on first start, enabling
  clearnet+onion routing without any `DAEMON_ARGS`.  Users can override with
  `-onlynet=onion` (onion only) or `-noonion` (disable Tor).

### Fixed

- **`DAEMON_ARGS` appended on every restart** (`docker/entrypoint.sh`): the
  block now runs only once per data directory.  Subsequent container restarts
  log a warning instead of silently growing `jumpcoin.conf` with duplicate
  entries.
- **`DAEMON_ARGS` dash-syntax in conf file** (`docker/entrypoint.sh`): leading
  dashes are stripped and each option is written on its own line, so
  `-proxy=127.0.0.1:9050 -onlynet=onion` is correctly expanded to two
  separate `key=value` lines that the Bitcoin-style config parser understands.
- **Default-credential warning** (`docker/entrypoint.sh`): the entrypoint now
  logs a prominent warning when `RPC_USER`/`RPC_PASSWORD` are left at the
  default `jumpcoin`/`jumpcoin` placeholders.
- **Tor supervisord restart loop** (`docker/supervisord.conf`): the `tor`
  program block now uses `autorestart=unexpected` + `exitcodes=0` so that
  the standard (non-Tor) image no longer spins through 10 failed restart
  attempts on startup when `/usr/bin/tor` is absent.
- **Untracked `nohup` child in desktop launcher** (`docker/launch-jumpcoin-qt.sh`):
  the script now delegates to `supervisorctl start/restart` via the Unix
  socket instead of spawning an untracked `nohup` process outside the
  supervision tree.  Added `set -euo pipefail`.
- **Stale supervisord comments** (`docker/supervisord.conf`): corrected the
  claim that supervisord runs as the `jumpcoin` user (it runs as root so it
  can `setuid` to `debian-tor`); updated the priority table to match actual
  values (pcmanfm=25, tor=40, jumpcoin-qt=50; removed the non-existent
  jumpcoind entry).
- **`/dev/shm` Config entry in CA template** (`templates/jumpcoin-qt.xml`):
  the broken `Type="Variable" Target="/dev/shm"` entry (which set an env var
  named `/dev/shm` rather than actually sizing shared memory) has been replaced
  with `<ExtraParams>--shm-size=256m</ExtraParams>`.
- **peers.dat default host path** (`templates/jumpcoin-qt.xml`): corrected
  from `/mnt/user/appdata/jumpcoin/peers.dat` to
  `/mnt/user/appdata/jumpcoin/.jumpcoin/peers.dat` to be consistent with the
  Appdata Path mount.
- **`RPC Allow IP` default** (`templates/jumpcoin-qt.xml`): changed from
  `0.0.0.0/0` (world-open) to `127.0.0.1/32` (localhost only).
- **CA template simplified** (`templates/jumpcoin-qt.xml`): removed the
  `peers.dat Path`, `Display Width/Height/Depth`, and `RPC Username` Config
  entries to reduce UI clutter.  Display settings use image defaults; RPC
  username is fixed to `jumpcoin`.  `RPC Port` and `P2P Port` are now
  `Required="false"`.  `VNC Password` moved to `Display="always"` since it is
  security-relevant.

### Changed

- **CI build cache** (`.github/workflows/docker.yml`): switched from a
  registry-backed cache (which caused BuildKit hangs on the first run) to
  GitHub Actions layer cache (`type=gha`, scoped per variant).  Added
  `actions: write` permission to the workflow job.

---

## [1.0.0] - 2026-06-09

First tagged release of the all-in-one Docker image.  Published to
`ghcr.io/roalkege/jumpcoin` with both the standard and the Tor
image variant.

### Added

- **Multi-stage Dockerfile** that builds `jumpcoind` and `jumpcoin-qt`
  from the in-tree source on `ubuntu:22.04` (Qt 5, BDB 5.3, libzmq,
  libevent, Boost, OpenSSL).
- **Headless X stack** so the Qt wallet renders without a physical
  display: Xvfb, Openbox window manager, TigerVNC, noVNC + websockify.
- **Browser-based GUI** at `http://<host>:6080/vnc.html` (no VNC client
  required).
- **Embedded full node** in the same container: `server=1` makes the
  Qt process serve JSON-RPC on port 31240.  Replaces the standalone
  `jumpcoind` (which would have collided with Qt's data-dir lock).
- **Desktop shortcut** (`~/Desktop/jumpcoin-qt.desktop`) and an
  Openbox right-click menu entry to re-launch the wallet if it
  crashes.  Supervisord also restarts it automatically in the
  background.
- **Pre-seeded `peers.dat`** can be mounted read-only from the host
  to bootstrap on networks where the DNS seeds are dead.
- **GitHub Actions workflow** (`.github/workflows/docker.yml`) that
  builds and pushes the image to GHCR on every `v*` tag.  Uses a
  per-variant `buildcache` tag in the registry to cut rebuild time
  from ~5 min to ~2 min.
- **Unraid Community Applications support**:
  `ca_profile.xml`, `templates/jumpcoin-qt.xml`.  Category: Finance:Crypto.
- **Official Jumpcoin wallet logo** as `icon.png` (256x256, RGBA,
  the teal "J" from `src/qt/res/icons/bitcoin.png`).
- **Host bind mount** for persistence (`./data/.jumpcoin`) instead of
  an anonymous docker volume, so `tar`/`rsync` backups are trivial.
- **Legal disclaimer** at the top of the README covering warranty,
  liability, and user responsibilities (no affiliation with the
  Jumpcoin developers or the Jumperbillijumper YouTube channel).
- **Unraid manual install guide** with a step-by-step WebGUI walkthrough
  covering the critical `shm_size=1g` setting and the file-vs-directory
  gotcha for the `peers.dat` bind.
- **Tor support (`:tor` image variant)**:
  - Build-arg `WITH_TOR=true` produces an image with the Tor daemon
    pre-installed.
  - Bundled Tor runs under supervisord, listening on SOCKS5
    `127.0.0.1:9050` and control `127.0.0.1:9051`.
  - Clearnet+onion is the default; user can override via `DAEMON_ARGS`:
    `-onlynet=onion` (onion only) or `-noonion` (ignore bundled tor).

### Fixed

- Data-dir lock collision: removed the redundant `jumpcoind`
  supervisord block.  `jumpcoin-qt` is the only wallet process and
  holds the lock exclusively.
- `disablewallet=1` patch in the entrypoint: existing config files
  on upgrade get the flag injected so the Qt process always owns the
  wallet (Send/Receive/Staking tabs are visible).
- chown on read-only bind mounts (e.g. user-supplied `peers.dat`)
  no longer aborts the entrypoint.
- HEALTHCHECK now also verifies the `jumpcoin-qt` process is alive,
  not just the TCP ports.

### Notes

- The Coin source itself (Bitcoin Core 0.13.2 fork) is unchanged.
- Default credentials (`jumpcoin`/`jumpcoin`) are still placeholders
  in the compose file and the CA template; users are explicitly
  warned to change them before exposing port 31240.
- Testnet / regtest is not wired up; mainnet only.

---

## Historical (pre-Docker)

Versions before 1.0.0 refer to the **Coin source tree** that this
repository carried (`src/`) until the move to v28.  They are not Docker image tags; they
exist here only for reference.

### [Jumpcoin 2.0] - 2018-03-19

- Commit `cd955b1` - "Jumpcoin 2.0 release"
- Switched consensus from pure PoW to pure PoS.
- Block reward: 2 JUMP (0.4 JUMP dev donation).
- 60-second block time.
- Client version `v13.2.0` (`src/clientversion.h`).

### [1.1] - 2018-03-18

- Commit `6451514` - "Rename Master to Jumpcoin 1.1"

### [1.0]

- Commit `f336ecd` - "last change new version"
- Initial public release of the Jumpcoin code base, forked from
  Bitcoin Core 0.13.2.

---

[Unreleased]: https://github.com/Roalkege/jumpcoin/compare/v1.0.10...HEAD
[1.0.10]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.10
[1.0.9]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.9
[1.0.8]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.8
[1.0.7]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.7
[1.0.6]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.6
[1.0.0]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.0
[1.0.1]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.1
[1.0.2]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.2
[1.0.3]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.3
[1.0.4]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.4
[1.0.5]: https://github.com/Roalkege/jumpcoin/releases/tag/v1.0.5
[Unreleased URL placeholder]: #
[Historical URL placeholder]: #

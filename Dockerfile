# syntax=docker/dockerfile:1.6

# ==============================================================================
#  Jumpcoin Qt-Wallet Container
#  - Builds jumpcoind + jumpcoin-qt from the official upstream source
#  - Runs Xvfb, x11vnc, noVNC and the Qt wallet in one container
#  - Wallet is reachable via browser (noVNC) or any VNC client
# ==============================================================================

ARG UBUNTU_VERSION=24.04
ARG BDB_VERSION=6.2.32
ARG BDB_PREFIX=/opt/bdb

# ------------------------------------------------------------------------------
#  Stage 1a: Toolchain and build dependencies
# ------------------------------------------------------------------------------
FROM ubuntu:${UBUNTU_VERSION} AS toolchain

ARG DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        autotools-dev \
        automake \
        autoconf \
        libtool \
        pkg-config \
        bsdmainutils \
        python3 \
        ca-certificates \
        git \
        curl \
        libboost-dev \
        libevent-dev \
        libsqlite3-dev \
        libqrencode-dev \
        libminiupnpc-dev \
        libzmq3-dev \
        qtbase5-dev \
        qttools5-dev \
        qttools5-dev-tools \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
#  Stage 1b: Berkeley DB 6.2.32 (static)
#
#  The official v28 binaries are built without BDB and cannot open a legacy
#  wallet.dat directly.  Keeping BDB lets this image load the wallet created
#  by Jumpcoin 13.x; migrating it to SQLite stays optional.
# ------------------------------------------------------------------------------
FROM toolchain AS bdb

ARG BDB_VERSION
ARG BDB_PREFIX

RUN curl -fsSL "https://download.oracle.com/berkeley-db/db-${BDB_VERSION}.tar.gz" \
        | tar -xz -C /tmp \
    && cd "/tmp/db-${BDB_VERSION}/build_unix" \
    && CXXFLAGS="-std=c++17" ../dist/configure \
        --prefix="${BDB_PREFIX}" \
        --enable-cxx \
        --disable-shared \
        --disable-replication \
        --with-pic \
    && make -j"$(nproc)" libdb_cxx-6.2.a libdb-6.2.a \
    && make install_lib install_include \
    && rm -rf "/tmp/db-${BDB_VERSION}"

# ------------------------------------------------------------------------------
#  Stage 1c: Jumpcoin
#
#  Built from the official repository.  The commit is what gets fetched, so a
#  moved tag can never change the build.  To upgrade, update both values.
# ------------------------------------------------------------------------------
FROM toolchain AS builder

ARG BDB_PREFIX
ARG JUMPCOIN_REPO=https://github.com/Jumperbillijumper/jumpcoin.git
ARG JUMPCOIN_VERSION=v28.4.2-beta4
ARG JUMPCOIN_COMMIT=d2475a8653517f69babbf6d991e2e87ea82b99d0

WORKDIR /src

RUN git init -q . \
    && git fetch -q --depth 1 "${JUMPCOIN_REPO}" "${JUMPCOIN_COMMIT}" \
    && git checkout -q FETCH_HEAD \
    && echo "Building Jumpcoin ${JUMPCOIN_VERSION} ($(git rev-parse HEAD))"

# Fixes that are submitted upstream but not part of the pinned commit yet.  The
# build fails if one no longer applies; delete it once JUMPCOIN_COMMIT has it.
COPY docker/patches/ /tmp/patches/
RUN for p in /tmp/patches/*.patch; do \
        echo "Applying ${p##*/}"; \
        git apply --verbose "$p" || exit 1; \
    done

COPY --from=bdb ${BDB_PREFIX} ${BDB_PREFIX}

RUN find . \( -name '*.sh' -o -name config.guess -o -name config.sub \) -exec chmod +x {} + \
    && ./autogen.sh \
    && ./configure \
        --prefix=/usr/local \
        --with-gui=qt5 \
        --with-sqlite=yes \
        --with-bdb \
        --disable-tests \
        --disable-bench \
        --disable-fuzz-binary \
        --disable-man \
        BDB_LIBS="-L${BDB_PREFIX}/lib -ldb_cxx-6.2" \
        BDB_CFLAGS="-I${BDB_PREFIX}/include" \
    && make -j"$(nproc)" \
    && make install-strip DESTDIR=/install

# ------------------------------------------------------------------------------
#  Stage 2: Runtime
# ------------------------------------------------------------------------------
FROM ubuntu:${UBUNTU_VERSION} AS runtime

ARG DEBIAN_FRONTEND=noninteractive
ARG NOVNC_VERSION=1.5.0
ARG WEBSOCKIFY_VERSION=0.12.0
ARG TOR_DIST=noble
# WITH_TOR=true bundles the Tor daemon into the image and starts it
# under supervisord.  The wallet then reaches onion peers through the
# bundled SOCKS5 proxy at 127.0.0.1:9050.  Combined with the
# DAEMON_ARGS env var the user can choose:
#   -proxy=127.0.0.1:9050                  (clearnet + onion, default)
#   -proxy=127.0.0.1:9050 -onlynet=onion   (onion-only)
#   -noonion                                (ignore the bundled tor)
ARG WITH_TOR=false

ENV HOME=/home/jumpcoin \
    DISPLAY=:99 \
    DISPLAY_WIDTH=1280 \
    DISPLAY_HEIGHT=800 \
    DISPLAY_DEPTH=24 \
    VNC_PORT=5900 \
    NOVNC_PORT=6080 \
    RPC_USER=jumpcoin \
    RPC_PASSWORD=jumpcoin \
    RPC_PORT=31240 \
    P2P_PORT=31242 \
    RPC_EXPOSE=false \
    WALLET_RPCALLOWIP=127.0.0.1 \
    VNC_SECURITY_TYPES=VncAuth \
    DAEMON_ARGS= \
    TOR_BOOTSTRAP_ENABLED=true \
    CLEARNET_BOOTSTRAP_ENABLED=true \
    TOR_SOCKS_PORT=9050 \
    TOR_CONTROL_PORT=9051

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        gnupg \
        supervisor \
        xvfb \
        xauth \
        openbox \
        menu \
        fonts-dejavu-core \
        fonts-liberation \
        libfontconfig1 \
        libgl1-mesa-dri \
        libgl1 \
        libegl1 \
        libdbus-1-3 \
        libxkbcommon0 \
        libxcb-cursor0 \
        libxcb-icccm4 \
        libxcb-image0 \
        libxcb-keysyms1 \
        libxcb-randr0 \
        libxcb-render-util0 \
        libxcb-shape0 \
        libxcb-sync1 \
        libxcb-xfixes0 \
        libxcb-xinerama0 \
        libxcb-xkb1 \
        libxkbcommon-x11-0 \
        libqt5core5t64 \
        libqt5dbus5t64 \
        libqt5gui5t64 \
        libqt5network5t64 \
        libqt5widgets5t64 \
        libqrencode4 \
        libevent-2.1-7t64 \
        libevent-core-2.1-7t64 \
        libevent-extra-2.1-7t64 \
        libevent-pthreads-2.1-7t64 \
        libsqlite3-0 \
        libzmq5 \
        libminiupnpc17 \
        procps \
        python3 \
        tigervnc-tools \
        x11vnc \
        netcat-openbsd \
        # Desktop helpers (file manager draws clickable icons on the
        # Openbox desktop; thunar would also work but is much bigger)
        pcmanfm \
        autocutsel \
        # Debug helpers (screenshotting, querying the X display, etc.)
        x11-utils \
        xclip \
        xsel \
        imagemagick \
    && rm -rf /var/lib/apt/lists/*

# Optional Tor daemon. Only installed when the image is built with
# WITH_TOR=true (e.g. the :tor tag); the :latest tag stays slim.
#
# Use the Tor Project's signed package repository instead of the Ubuntu
# package so :tor images contain a supported client and current directory
# metadata.
RUN if [ "$WITH_TOR" = "true" ]; then \
        curl -fsSL https://deb.torproject.org/torproject.org/A3C4F0F979CAA22CDBA8F512EE8CBC9E886DDD89.asc \
            | gpg --dearmor -o /usr/share/keyrings/deb.torproject.org-keyring.gpg \
        && echo "deb [signed-by=/usr/share/keyrings/deb.torproject.org-keyring.gpg] https://deb.torproject.org/torproject.org ${TOR_DIST} main" \
            > /etc/apt/sources.list.d/torproject.list \
        && apt-get update && apt-get install -y --no-install-recommends \
            tor \
            deb.torproject.org-keyring \
            torsocks \
        && rm -rf /var/lib/apt/lists/* ; \
    fi

# noVNC + websockify
RUN mkdir -p /opt/novnc /opt/websockify \
    && curl -fsSL "https://github.com/novnc/noVNC/archive/v${NOVNC_VERSION}.tar.gz" \
        | tar -xz -C /opt/novnc --strip-components=1 \
    && curl -fsSL "https://github.com/novnc/websockify/archive/v${WEBSOCKIFY_VERSION}.tar.gz" \
        | tar -xz -C /opt/websockify --strip-components=1 \
    && ln -sf /opt/websockify/websockify.py /usr/local/bin/websockify \
    && chmod +x /opt/novnc/utils/novnc_proxy \
    && chmod +x /opt/websockify/websockify.py

# Copy binaries from the build stage and fail early on missing libraries.
# Both programs create a data directory even for --version; keep it out of the
# image.
COPY --from=builder /install/usr/local/bin/ /usr/local/bin/
RUN for bin in jumpcoind jumpcoin-qt jumpcoin-cli jumpcoin-tx jumpcoin-wallet; do \
        if ldd "/usr/local/bin/${bin}" | grep 'not found'; then exit 1; fi; \
    done \
    && export HOME=/tmp/version-check \
    && jumpcoind --version \
    && QT_QPA_PLATFORM=offscreen jumpcoin-qt --version \
    && rm -rf /tmp/version-check

# Container layout
# Ubuntu 24.04 images ship an "ubuntu" user that already occupies UID 1000.
RUN { userdel -r ubuntu 2>/dev/null || true; } \
    && groupadd -g 1000 jumpcoin \
    && useradd -u 1000 -g jumpcoin -m -d /home/jumpcoin -s /bin/bash jumpcoin \
    && if getent group debian-tor >/dev/null 2>&1; then \
           usermod -a -G debian-tor jumpcoin; \
       fi \
    && mkdir -p /home/jumpcoin/.jumpcoin /var/log/supervisor /var/run \
    && chown -R jumpcoin:jumpcoin /home/jumpcoin

COPY docker/entrypoint.sh    /usr/local/bin/entrypoint.sh
COPY docker/start-vnc.sh     /usr/local/bin/start-vnc
COPY docker/start-jumpcoin-qt.sh /usr/local/bin/start-jumpcoin-qt
COPY docker/supervisord.conf /etc/supervisor/supervisord.conf
COPY docker/menu.xml         /etc/xdg/openbox/menu.xml
COPY docker/launch-jumpcoin-qt.sh /usr/local/bin/launch-jumpcoin-qt
COPY docker/tor-bootstrap-peers.txt /etc/jumpcoin/tor-bootstrap-peers
COPY docker/clearnet-bootstrap-peers.txt /etc/jumpcoin/clearnet-bootstrap-peers

# Tor config is only relevant in the :tor variant; the file is still
# copied unconditionally so the runtime image is identical between
# variants except for the WITH_TOR-built-in dependency.
COPY docker/torrc            /etc/tor/torrc

# /var/lib/tor is the Tor data dir (DataDirectory in torrc).  Owner
# is the debian-tor user created by the tor package; tor refuses to
# start if it can't write here.
RUN if [ "$WITH_TOR" = "true" ]; then \
        mkdir -p /var/lib/tor /var/log/tor \
        && chown -R debian-tor:debian-tor /var/lib/tor /var/log/tor ; \
    fi

RUN sed -i 's/\r$//' /usr/local/bin/entrypoint.sh /usr/local/bin/start-vnc /usr/local/bin/start-jumpcoin-qt /usr/local/bin/launch-jumpcoin-qt \
        /etc/supervisor/supervisord.conf \
    && chmod +x /usr/local/bin/entrypoint.sh /usr/local/bin/start-vnc /usr/local/bin/start-jumpcoin-qt /usr/local/bin/launch-jumpcoin-qt

EXPOSE 6080 5900 31240 31242

VOLUME ["/home/jumpcoin/.jumpcoin"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=5 \
    CMD nc -z 127.0.0.1 ${NOVNC_PORT} \
        && nc -z 127.0.0.1 ${RPC_PORT} \
        && pgrep -x jumpcoin-qt >/dev/null \
        || exit 1

WORKDIR /home/jumpcoin

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

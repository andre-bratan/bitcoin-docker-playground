#
# Dockerfile to build a Bitcoin Core image
#
# It is actually two-in-one, i.e. contains two ways to get Bitcoin Core executables:
# - use a copy of official pre-built signed binaries (USE_PATCHES=false)
# - build them from source (USE_PATCHES=true). Bonus feature: in this case you can also apply custom patches (put them in "patches/NN-*.patch" files) during the process
#
# Note: this document's examples in comments suppose you tag the resulting image as "bitcoin-custom"

# ------------

#
# == Common ARGs ==
#
ARG USE_PATCHES=true

ARG GIT_REPO="https://github.com/bitcoin/bitcoin.git"
ARG VERSION="32.1"
ARG COMMIT="f0de87f040621468b956f01f526a43a010310501"

# ------------

#
# == Build Stage (build from source) ==
#
# Original idea from:
# - https://github.com/mjmckinnon/docker-ubuntubuild
# - https://github.com/mjmckinnon/docker-bitcoincore
# Copyright (c) 2021 Michael McKinnon, MIT License
FROM debian:trixie-slim AS builder-patches-true
ENV DEBIAN_FRONTEND="noninteractive"

# Build dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        cmake \
        git \
        pkgconf \
        python3 \
        libboost-dev \
        libevent-dev \
        libsqlite3-dev \
        libzmq3-dev \
        capnproto \
        libcapnp-dev \
    && update-ca-certificates \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Download sources
ARG COMMIT
ARG GIT_REPO
#ARG VERSION

ENV TARGET="/root/bitcoin"

RUN git init "${TARGET}" \
    && cd "${TARGET}" \
    && git remote add origin "${GIT_REPO}" \
    && git fetch --depth 1 --tags origin "${COMMIT}" \
    && git checkout FETCH_HEAD \
    && git rev-parse HEAD \
    && tag=$(git tag --points-at HEAD | head -n1) \
    && echo "== Building: ${tag:-no tag} =="

WORKDIR "${TARGET}"

# Patches
COPY patches/ /tmp/patches/

RUN set -e; \
    if [ -d /tmp/patches ] && ls /tmp/patches/[0-9][0-9]*.patch >/dev/null 2>&1; then \
        echo "== Checking patches =="; \
        for f in /tmp/patches/[0-9][0-9]*.patch; do \
            [ -f "$f" ] || continue; \
            echo "Checking: $(basename "$f")"; \
            git apply --check "$f"; \
        done; \
        echo "== Applying patches =="; \
        for f in /tmp/patches/[0-9][0-9]*.patch; do \
            [ -f "$f" ] || continue; \
            echo "Applying: $(basename "$f")"; \
            git apply "$f"; \
        done; \
    else \
        echo "== No patches to apply =="; \
    fi
#    fi \
#    && rm -rf /tmp/patches \
#    && rm -rf .git

# Configure
# https://github.com/bitcoin/bitcoin/blob/master/doc/build-unix.md
# HINT: Run "cmake -B build -LH" to see the full list of available options
#RUN cmake -B build -LH
#RUN exit 1
RUN cmake -B build \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_BENCH=OFF \
        -DBUILD_BITCOIN_BIN=ON \
        -DBUILD_CLI=ON \
        -DBUILD_DAEMON=ON \
        -DBUILD_GUI=OFF \
        -DBUILD_TESTS=OFF \
        -DBUILD_TX=ON \
        -DBUILD_UTIL=ON \
        -DBUILD_WALLET_TOOL=ON \
        -DWITH_QRENCODE=OFF
# HINT: Other build options
# -DCMAKE_EXE_LINKER_FLAGS="-static-libstdc++" \
# -DBUILD_SHARED_LIBS=ON \
# -DENABLE_IPC=ON \
# -DENABLE_WALLET=ON \
# -DWITH_ZMQ=ON

# Build
RUN cmake --build build --parallel "$(nproc)"

# Install
RUN mkdir -p /dist-files \
    && DESTDIR=/dist-files cmake --install build \
    && strip /dist-files/usr/local/bin/* \
    && find /dist-files -name "lib*.la" -delete \
    && find /dist-files -name "lib*.a" -delete \
    \
    # Generate default bitcoin.conf example
    && ./contrib/devtools/gen-bitcoin-conf.sh \
    && mkdir -p /dist-files/usr/local/share/examples \
    && cp share/examples/bitcoin.conf /dist-files/usr/local/bitcoin.conf \
    \
    && cd .. && rm -rf ${TARGET}

# HINT: A robust approach to discover the RUNTIME (next stage's) dependencies after building is to run:
#RUN ldd /dist-files/usr/local/bin/bitcoind
#RUN exit 1
# then analyze the output and install only the libraries it actually needs.

# ------------

#
# == Build Stage (use official pre-built signed binaries) ==
#
# Based on:
# - https://github.com/willcl-ark/bitcoin-core-docker
# Copyright (c) 2026 Will Clark, Copyright (c) 2015 Rui Marinho
#
# This stage uses pre-built binaries pulled from "bitcoincore.org" or "bitcoin.org" (or both) as availability dictates.
# These binaries are built using the Bitcoin Core [reproducible build](https://github.com/bitcoin/bitcoin/blob/master/contrib/guix/README.md) system,
#    and signatures attesting to them can be found in the [guix.sigs](https://github.com/bitcoin-core/guix.sigs) repo.
# Signatures are checked in the build process for these docker images using the
#   [verify_binaries.py](https://github.com/bitcoin/bitcoin/tree/master/contrib/verify-binaries) script from the "bitcoin/bitcoin" GitHub repository.
#
# See comments for what has been changed comparing to the original [Dockerfile](https://github.com/willcl-ark/bitcoin-core-docker/blob/master/master/Dockerfile)
FROM debian:trixie-slim AS builder-patches-false
ENV DEBIAN_FRONTEND="noninteractive"

RUN apt-get update -y \
  && apt-get install -y ca-certificates curl git gnupg gosu python3 wget --no-install-recommends \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# added line (to avoid hard-code)
ARG VERSION

ARG TARGETPLATFORM
# changed line (constant replaced with variable)
ENV BITCOIN_VERSION="${VERSION}"
ENV SIGS_REPO_URL="https://github.com/bitcoin-core/guix.sigs.git"
ENV SIGS_CLONE_DIR="guix.sigs"
ENV VERIFY_SCRIPT_URL="https://raw.githubusercontent.com/bitcoin/bitcoin/v${BITCOIN_VERSION}/contrib/verify-binaries/verify.py"
ENV TMPDIR="/tmp/bitcoin_verify_binaries"

RUN set -ex \
  && if echo $BITCOIN_VERSION | grep -q "rc" ; then \
       VERIFY_VERSION=$(echo $BITCOIN_VERSION | sed 's/\(.*\)rc\([0-9]*\)/\1-rc\2/'); \
     else \
       VERIFY_VERSION=$BITCOIN_VERSION; \
     fi \
  && echo "$VERIFY_VERSION" \
  && if [ "${TARGETPLATFORM}" = "linux/amd64" ]; then export TARGETPLATFORM=x86_64-linux-gnu; fi \
  && if [ "${TARGETPLATFORM}" = "linux/arm64" ]; then export TARGETPLATFORM=aarch64-linux-gnu; fi \
  && if [ "${TARGETPLATFORM}" = "linux/arm/v7" ]; then export TARGETPLATFORM=arm-linux-gnueabihf; fi \
  && git clone ${SIGS_REPO_URL} ${SIGS_CLONE_DIR} \
  && gpg --import "${SIGS_CLONE_DIR}"/builder-keys/* \
  && curl -o verify.py ${VERIFY_SCRIPT_URL} \
  && chmod +x verify.py \
  && ./verify.py \
    --min-good-sigs 6 pub "${VERIFY_VERSION}-${TARGETPLATFORM}" \
  && tar -xzf "${TMPDIR}.${VERIFY_VERSION}-${TARGETPLATFORM}/bitcoin-${BITCOIN_VERSION}-${TARGETPLATFORM}.tar.gz" -C /opt \
  && rm -rf ${SIGS_CLONE_DIR} \
  && rm -rf ${TMPDIR} \
  && rm -rf /opt/bitcoin-${BITCOIN_VERSION}/bin/bitcoin-qt

# added command (make results look the same as in "builder-patches-false" stage)
RUN mkdir -p /dist-files/usr/local \
    && mv /opt/bitcoin-${BITCOIN_VERSION}/* /dist-files/usr/local/

# ------------

#
# == This is an intermediate builder stage to "merge" different ways of building the image
#
FROM builder-patches-${USE_PATCHES} AS builder

# ------------

#
# == Final stage ==
#
FROM debian:trixie-slim AS final
ENV DEBIAN_FRONTEND="noninteractive"

# Runtime dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
       gosu \
       libboost-filesystem1.88.0 \
       libboost-thread1.88.0 \
       libcapnp-1.1.0 \
       libevent-2.1-7 \
       libevent-extra-2.1-7t64 \
       libevent-pthreads-2.1-7t64 \
       libsqlite3-0 \
       libzmq5 \
       && apt-get autoremove -y \
       && apt-get clean \
       && rm -rf /var/lib/apt/lists/* /var/cache/apt/* /tmp/* /var/tmp/*

# Environment
ENV UID=101
ENV GID=101
#ENV BITCOIN_DATA=/home/bitcoin/.bitcoin

# User
RUN groupadd --gid ${GID} bitcoin \
    && useradd --create-home --no-log-init -u ${UID} -g ${GID} bitcoin \
    && mkdir /home/bitcoin/.bitcoin \
    && chown bitcoin:bitcoin /home/bitcoin/.bitcoin
# Note: pre-creation of ".bitcoin" folder is important because otherwise it will be owned by "root" (as a result of VOLUME instruction below)

# Data
VOLUME ["/home/bitcoin/.bitcoin"]

# Network
# Ports order:
# - RPC - DO NOT EXPOSE TO THE INTERNET!
# - P2P
# - Onion
#> Mainnet
EXPOSE 8332 8333 8334
#> Testnet
EXPOSE 18332 18333 18334
#> Regtest
EXPOSE 18443 18444 18445
#> Signet
EXPOSE 38332 38333 38334

# Metadata
ARG COMMIT
ARG GIT_REPO
ARG VERSION

LABEL \
    org.opencontainers.image.title="Bitcoin Core" \
    org.opencontainers.image.description="Bitcoin Core v${VERSION}" \
    org.opencontainers.image.version="v${VERSION}" \
    org.opencontainers.image.revision="${COMMIT}" \
    org.opencontainers.image.source="${GIT_REPO}" \
    org.opencontainers.image.authors="Andre Bratan"

# Executables
COPY --from=builder /dist-files/ /
# HINTS:
# Bitcoin executables will be located in "/usr/local/bin/"
# Example configuration file will be "/usr/local/bitcoin.conf"

COPY docker-entrypoint.sh /docker-entrypoint.sh

# Startup
USER bitcoin
ENTRYPOINT ["/docker-entrypoint.sh"]
CMD ["bitcoind"]

# HINTS:
# To check any missing runtime dependencies run: `docker run --rm --entrypoint ldd bitcoin-custom /usr/local/bin/bitcoind`
# To make sure the main executable starts run  : `docker run --rm bitcoin-custom bitcoind -version`
# To check executables run: `docker run --rm bitcoin-custom find / -type f -name "bitcoin*"` - output must be the same for both build ways ("builder-patches-false" and "builder-patches-true")

# ------------

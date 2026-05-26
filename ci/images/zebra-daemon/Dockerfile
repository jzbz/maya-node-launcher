FROM rust:1.91.0-trixie AS builder
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# ZcashFoundation/zebra PR #10633 head:
# "fix(zebrad): retry explicit missing inventory without poisoning peers"
# Fixes the mainnet sync stall affecting zebrad 4.4.1 (ZcashFoundation/zebra#5709).
ARG ZEBRA_COMMIT=325ce88ce42c55dbd899ad2118c84939f24a6b11
ARG FEATURES="default-release-binaries"

# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    git \
    libclang-dev \
    protobuf-compiler \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN git init && \
    git remote add origin https://github.com/ZcashFoundation/zebra.git && \
    git fetch --depth 1 origin "${ZEBRA_COMMIT}" && \
    git checkout "${ZEBRA_COMMIT}"

RUN cargo build --locked --release --features "${FEATURES}" --package zebrad --bin zebrad

FROM debian:trixie-slim

ARG UID=1000
ARG GID=${UID}
ARG USER="zebra"
ARG HOME="/home/${USER}"

# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
    adduser \
    curl \
    && rm -rf /var/lib/apt/lists/*

RUN addgroup --quiet --gid "${GID}" "${USER}" && \
    adduser --quiet --gid "${GID}" --uid "${UID}" --home "${HOME}" \
    "${USER}" --disabled-password --gecos ""

WORKDIR ${HOME}
RUN chown -R "${UID}:${GID}" "${HOME}"

ENV UID="${UID}"
ENV GID="${GID}"
ENV USER="${USER}"
ENV HOME="${HOME}"

# Upstream entrypoint.sh drops privileges with setpriv (from util-linux, already
# present in debian:trixie-slim), so no gosu is needed.
COPY --from=builder /src/target/release/zebrad /usr/local/bin/
COPY --from=builder /src/docker/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

ENTRYPOINT ["entrypoint.sh"]
CMD ["zebrad"]


FROM debian:12

# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
  ca-certificates gnupg2 apt-transport-https curl \
  && rm -rf /var/lib/apt/lists/*

ARG ZCASH_SIGNING_KEY_ID=1D05FDC66B372CFE

COPY version /version

# hadolint ignore=DL3008,DL3059
RUN apt-key adv --keyserver hkp://keyserver.ubuntu.com:80 --recv-keys $ZCASH_SIGNING_KEY_ID \
  && echo "deb [arch=amd64] https://apt.z.cash/ bookworm main" > /etc/apt/sources.list.d/zcash.list \
  && apt-get update \
  && VERSION=$(cat /version) \
  && apt-get install -y --no-install-recommends "zcash=${VERSION}" \
  && zcashd --version \
  && rm -rf /var/lib/apt/lists/*

RUN useradd --home-dir /srv/zcashd --shell /bin/bash --create-home --uid 2001 zcashd \
  && mkdir -p /srv/zcashd/.zcash \
  && touch /srv/zcashd/.zcash/zcash.conf \
  && chown -R zcashd /srv/zcashd

COPY entrypoint.sh /entrypoint.sh

USER zcashd
WORKDIR /srv/zcashd

EXPOSE 8232 8233

ENTRYPOINT ["/entrypoint.sh"]

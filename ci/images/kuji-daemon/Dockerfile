########################################################################################
# Build
########################################################################################

FROM golang:1.20.8-alpine AS build

WORKDIR /app
COPY version /version
ARG COMMIT=dbaebf1b1e522a2b73e0fe7d04a10e93b1d4f930
ARG ARCH=x86_64
# hadolint ignore=DL3018
RUN apk update \
  && apk add --no-cache git make gcc build-base ca-certificates linux-headers

# See https://github.com/CosmWasm/wasmvm/releases
ADD https://github.com/CosmWasm/wasmvm/releases/download/v1.3.0/libwasmvm_muslc.aarch64.a /lib/libwasmvm_muslc.aarch64.a
ADD https://github.com/CosmWasm/wasmvm/releases/download/v1.3.0/libwasmvm_muslc.x86_64.a /lib/libwasmvm_muslc.x86_64.a
# hadolint ignore=DL4006
RUN sha256sum /lib/libwasmvm_muslc.aarch64.a | grep b1610f9c8ad8bdebf5b8f819f71d238466f83521c74a2deb799078932e862722
# hadolint ignore=DL4006
RUN sha256sum /lib/libwasmvm_muslc.x86_64.a | grep b4aad4480f9b4c46635b4943beedbb72c929eab1d1b9467fe3b43e6dbf617e32

# Copy the library you want to the final location that will be found by the linker flag `-lwasmvm_muslc`
RUN cp /lib/libwasmvm_muslc.${ARCH}.a /lib/libwasmvm_muslc.a

RUN git init \
  && git remote add origin https://github.com/Team-Kujira/core \
  && git fetch --depth 1 origin "v$(cat /version)" \
  && git checkout $COMMIT \
  && BUILD_TAGS=muslc LEDGER_ENABLED=false LINK_STATICALLY=true make build

########################################################################################
# Deploy
########################################################################################

FROM debian:bullseye-slim
# hadolint ignore=DL3008
RUN apt-get update && apt-get install --no-install-recommends -y curl jq net-tools ca-certificates lz4 wget \
  && rm -rf /var/lib/apt/lists/*
COPY --from=build /app/build/kujirad /kujirad
COPY entrypoint.sh /entrypoint.sh
COPY app.toml /etc/kuji/app.toml

ENTRYPOINT ["/entrypoint.sh"]

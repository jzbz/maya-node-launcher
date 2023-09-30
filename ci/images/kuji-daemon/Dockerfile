########################################################################################
# Build
########################################################################################

FROM golang:1.19.7-alpine AS build

WORKDIR /app
COPY version /version
ARG COMMIT=ba5487e970c867c2e08c87d2a3afa3cd3cada7ab
ARG ARCH=x86_64

RUN apk update \
&& apk add --no-cache git=2.42.0-r0 make=4.4.1-r2 gcc=10.3.1_git20210424-r2 build-base=0.5-r3 ca-certificates=20230506-r0 linux-headers=6.5-r0


# See https://github.com/CosmWasm/wasmvm/releases
ADD https://github.com/CosmWasm/wasmvm/releases/download/v1.2.0/libwasmvm_muslc.aarch64.a /lib/libwasmvm_muslc.aarch64.a
ADD https://github.com/CosmWasm/wasmvm/releases/download/v1.2.0/libwasmvm_muslc.x86_64.a /lib/libwasmvm_muslc.x86_64.a
# hadolint ignore=DL4006
RUN sha256sum /lib/libwasmvm_muslc.aarch64.a | grep cba4b334893456c64df177939cbdd09afe4812432c02ae37d60d69a111b1b50d
# hadolint ignore=DL4006
RUN sha256sum /lib/libwasmvm_muslc.x86_64.a | grep 6f87082f7a62602f9725d529677f330b9c4dd4607887be52a86328c6c919495b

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

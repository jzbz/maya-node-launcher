########################################################################################
# Build
########################################################################################

FROM golang:1.21.8-alpine AS build

WORKDIR /app
COPY version /version
ARG COMMIT=690a0dece9372993178deb467e2f0ae49d0733ce
ARG ARCH=x86_64
# hadolint ignore=DL3018
RUN apk update \
  && apk add --no-cache git make gcc build-base ca-certificates linux-headers

# See https://github.com/CosmWasm/wasmvm/releases
ADD https://github.com/CosmWasm/wasmvm/releases/download/v1.5.2/libwasmvm_muslc.aarch64.a /lib/libwasmvm_muslc.aarch64.a
ADD https://github.com/CosmWasm/wasmvm/releases/download/v1.5.2/libwasmvm_muslc.x86_64.a /lib/libwasmvm_muslc.x86_64.a
# hadolint ignore=DL4006
RUN sha256sum /lib/libwasmvm_muslc.aarch64.a | grep e78b224c15964817a3b75a40e59882b4d0e06fd055b39514d61646689cef8c6e
# hadolint ignore=DL4006
RUN sha256sum /lib/libwasmvm_muslc.x86_64.a | grep e660a38efb2930b34ee6f6b0bb12730adccb040b6ab701b8f82f34453a426ae7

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
RUN apt-get update && apt-get install --no-install-recommends -y curl jq net-tools ca-certificates lz4 wget vim \
  && rm -rf /var/lib/apt/lists/*
COPY --from=build /app/build/kujirad /kujirad
COPY entrypoint.sh /entrypoint.sh
COPY app.toml /etc/kuji/app.toml

ENTRYPOINT ["/entrypoint.sh"]

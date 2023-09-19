########################################################################################
# Build
########################################################################################

FROM golang:1.19.7-alpine AS build

WORKDIR /app
COPY version /version
ARG COMMIT=8679ca51ea03dfbf08ec110366b6b0d6bd29ee4b
ARG ARCH=x86_64

RUN apk add git make gcc build-base ca-certificates linux-headers

# See https://github.com/CosmWasm/wasmvm/releases
ADD https://github.com/CosmWasm/wasmvm/releases/download/v1.4.0/libwasmvm_muslc.aarch64.a /lib/libwasmvm_muslc.aarch64.a
ADD https://github.com/CosmWasm/wasmvm/releases/download/v1.4.0/libwasmvm_muslc.x86_64.a /lib/libwasmvm_muslc.x86_64.a
RUN sha256sum /lib/libwasmvm_muslc.aarch64.a | grep 2a72c7062e3c791792b3dab781c815c9a76083a7997ce6f9f2799aaf577f3c25
RUN sha256sum /lib/libwasmvm_muslc.x86_64.a | grep 8ea2e3b5fae83e671da2bb51115adc88591045953f509955ec38dc02ea5a7b94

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
RUN apt-get update && apt-get install --no-install-recommends -y curl jq net-tools ca-certificates lz4 wget \
  && rm -rf /var/lib/apt/lists/*
# If testing download snapshots locally and uncomment either for testing
# COPY kujira_14225844.tar.lz4 /kujira.tar.lz4
# COPY kjnodes.tar.lz4 /kujira.tar.lz4
COPY --from=build /app/build/kujirad /kujirad
COPY entrypoint.sh /entrypoint.sh
COPY app.toml /etc/kuji/app.toml
EXPOSE 26657 26656 1317

ENTRYPOINT ["/entrypoint.sh"]
CMD ["/kujirad", "start"]

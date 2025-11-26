
FROM golang:1.22-alpine AS builder

# Required for CGO (because the RPC uses CGO)
# hadolint ignore=DL3018
RUN apk add --no-cache gcc musl-dev git

WORKDIR /src

ARG CARDANO_GO_COMMIT=813af46c31e2c908c5539256739ad5543eac92ae  
RUN git init && \
  git remote add origin https://gitlab.com/mayachain/cardano-go.git && \
  git fetch --depth 1 origin $CARDANO_GO_COMMIT && \
  git checkout $CARDANO_GO_COMMIT

# Build the RPC from the correct main package location
RUN CGO_ENABLED=1 CGO_CFLAGS="-D_LARGEFILE64_SOURCE" \
    go build -a -installsuffix cgo -o /out/cardano-rpc ./cmd/rpc

FROM ghcr.io/intersectmbo/cardano-node:10.5.3 AS runner

# hadolint ignore=DL3002
USER root
COPY --from=builder /out/cardano-rpc /usr/local/bin/cardano-rpc

ENTRYPOINT ["/usr/local/bin/cardano-rpc"]
########################################################################################
# Build
########################################################################################

FROM golang:1.20-bullseye AS build

WORKDIR /app
COPY version /version

ARG SRC_COMMIT=04ea8da5a1257a855e307ed61d245a2af2719757
RUN git init \
  && git remote add origin https://github.com/cosmos/gaia \
  && git fetch --depth 1 origin "v$(cat /version)" \
  && git checkout $SRC_COMMIT \
  && make build

########################################################################################
# Deploy
########################################################################################

FROM debian:bullseye-slim
RUN apt-get update && apt-get install --no-install-recommends -y curl jq \
  && rm -rf /var/lib/apt/lists/*
COPY --from=build /app/build/gaiad /gaiad
COPY entrypoint.sh /entrypoint.sh
COPY app.toml /etc/gaia/app.toml
CMD ["/entrypoint.sh"]

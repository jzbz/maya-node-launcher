########################################################################################
# Build
########################################################################################

FROM golang:1.20-bullseye AS build

WORKDIR /app
COPY version /version
ARG COMMIT=d33460ef8f50a1d76eea97e8d819f55034250e4a

RUN git init && \
  git remote add origin https://github.com/Team-Kujira/core && \
  git fetch --depth 1 origin "v$(cat /version)" && \
  git checkout $COMMIT && \
  make build


########################################################################################
# Deploy
########################################################################################

FROM debian:bullseye-slim
RUN apt-get update && apt-get install --no-install-recommends -y curl jq && \
  rm -rf /var/lib/apt/lists/*
COPY --from=build /app/build/kujirad /kujirad
COPY entrypoint.sh /entrypoint.sh
COPY app.toml /etc/kuji/app.toml
CMD ["/entrypoint.sh"]

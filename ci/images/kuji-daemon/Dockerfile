########################################################################################
# Build
########################################################################################

FROM golang:1.20-bullseye AS build

WORKDIR /app
COPY version /version

RUN git init && \
  git remote add origin https://github.com/Team-Kujira/core && \
  git fetch --depth 1 origin "v$(cat /version)" && \
  git checkout v0.8.5 && \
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

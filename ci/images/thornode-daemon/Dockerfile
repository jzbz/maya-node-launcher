FROM registry.gitlab.com/thorchain/thornode:builder-v4@sha256:a58b06a98485bcef78d7733cc6d66e8c62a306b1ec388a032469c592c5a71841 as build

ENV GOBIN=/go/bin
ENV GOPATH=/go
ENV CGO_ENABLED=0
ENV GOOS=linux

WORKDIR /app

RUN apt-get update && \
    apt-get -qy full-upgrade && \
    apt-get install -qy curl && \
    apt-get install -qy curl && \
    curl -sSL https://get.docker.com/ | sh

RUN systemctl start docker

ARG TAG=mainnet
ARG VERSION=1.116.0
# trunk-ignore(hadolint/SC2086)

RUN git init && \
git remote add origin https://gitlab.com/thorchain/thornode && \
git fetch --depth 1 origin develop && \
git checkout develop && \
git checkout $SRC_COMMIT

RUN make protob openapi install

CMD ["/entrypoint.sh"]

FROM registry.gitlab.com/thorchain/thornode:runner-base-v1@sha256:8fc433efa3e853b59cafe920654705e37c94228ae99cba6892933a61594c11f3

# Copy the compiled binaries over.
COPY --from=build /go/bin/generate /go/bin/thornode /go/bin/bifrost /usr/bin/
COPY --from=build /app/build/scripts /scripts

COPY app.toml  /etc/thornode/app.toml

# default to mainnet
ARG TAG=mainnet
ENV NET=$TAG

CMD ["/entrypoint.sh"]

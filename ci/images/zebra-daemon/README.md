# zebra (fork)

This image builds `zebrad` from the Maya fork of Zebra at a pinned commit
for OP_RETURN standardness support.

Source repo: `https://github.com/zlyzol/zebra.git`

Commit: `b7f3dc67c7c2b35296264f2f7e7d3c15a9b54f03`

## Building

Use the shared build script:

```bash
./ci/images/build.sh
```

Or build this image directly:

```bash
docker build -t registry.gitlab.com/mayachain/devops/node-launcher:zebra-daemon-$(cat version) .
```

## Running

```bash
docker run --rm -it \
  registry.gitlab.com/mayachain/devops/node-launcher:zebra-daemon-$(cat version)
```


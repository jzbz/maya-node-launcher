# zebra (fork)

This image builds `zebrad` from the Maya fork of Zebra at a pinned commit
for OP_RETURN standardness support.

Source repo: `https://github.com/zlyzol/zebra.git`

Commit: `607fd82c4250a85dbfcb977ceefb0ed102a57647`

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


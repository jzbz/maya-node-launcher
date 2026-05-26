# zebra (PR #10633 sync-stall fix)

Builds `zebrad` from **ZcashFoundation/zebra** at the head of
[PR #10633](https://github.com/ZcashFoundation/zebra/pull/10633)
— *"fix(zebrad): retry explicit missing inventory without poisoning peers"*.

This is a **stock** Zebra build (no Maya fork / OP_RETURN patch). Its purpose is
to validate the fix for the mainnet sync stall affecting `zebrad 4.4.1`, where
several Maya validators get stuck ~1,300+ blocks behind the tip with repeated
`Transaction(InternalDowncastError("...Elapsed(())"))` verification timeouts.

- Upstream issue: <https://github.com/ZcashFoundation/zebra/issues/5709>
- PR: <https://github.com/ZcashFoundation/zebra/pull/10633>
- Source repo: `https://github.com/ZcashFoundation/zebra.git`
- Pinned commit: `325ce88ce42c55dbd899ad2118c84939f24a6b11`

CI publishes it as:

```text
registry.gitlab.com/mayachain/devops/node-launcher:zebra-daemon-4.4.1-pr10633
```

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

# decred-daemon image

Builds a single-container `dcrd` full node from verified upstream source (`release-v2.1.7`) for MAYANode Bifrost.

## Build

```bash
cd ci/images/decred-daemon
docker build -t decred-daemon:$(cat version) .
```

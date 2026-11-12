# AGENTS.md

Guidance for AI coding agents working in node-launcher.

## Repository overview

Helm-chart-based deployment of MAYANodes and their supporting daemons on Kubernetes. Each supported chain has its own daemon chart; the umbrella `mayanode-stack` chart wires them together with bifrost, gateway, midgard, monitoring (loki, prometheus/grafana), and ancillary services.

This repo is the source of truth for deploying a node. The Maya protocol code lives in `mayachain/mayanode`; this repo just ships its container images.

## Commands

```bash
make help                 # Self-documenting target list
make helm                 # Install Helm 3
make helm-plugins         # Install Helm plugins (helm-diff)
make repos                # Add upstream Helm repositories
make tools                # Install Prometheus/Grafana/Loki/Metrics Server
make update-dependencies  # helm dependencies update on mayanode-stack
make update-trust-state   # Refresh statesync trusted height/hash + midgard blockstore
make pods                 # List MAYANode pods
make pre-install          # Pull + update deps + create secrets
```

For chart-only validation (no cluster needed):

```bash
helm lint <chain>-daemon/
helm template <chain>-daemon <chain>-daemon/
```

## Testing

There are no unit tests — this repo is configuration. Validation is:

1. `helm lint` on the affected chart(s)
2. `helm template` and inspect the rendered diff (especially when changing templates or default values)
3. CI runs the same on every MR

## Project structure

```text
<chain>-daemon/             One Helm chart per chain daemon:
                              arbitrum-daemon/   bitcoin-daemon/   bitcoin-cash-daemon/
                              avalanche-daemon/  cardano-daemon/   binance-daemon/
                              binance-smart-daemon/ dash-daemon/   dogecoin-daemon/
                              ethereum-daemon/   gaia-daemon/      kuji-daemon/
                              litecoin-daemon/   ...
bifrost/                    Bridge daemon chart
gateway/                    Public-facing gateway/proxy chart
loki/                       Logging
mayanode-stack/             Umbrella chart pulling the above as deps

ci/
  images/<name>/version     SOURCE OF TRUTH for image versions — CI rebuilds when bumped
  ...
common/                     Shared chart helpers/templates
docs/                       Operator-facing documentation
scripts/                    install-helm.sh, update-trust-state.sh, recover-keyshares.sh, etc.
```

## Code style

- YAML indentation: 2 spaces. Be consistent within a file.
- Use Helm template helpers (`{{ include "..." . }}`) rather than copying logic across charts.
- Keep `values.yaml` keys flat and self-documenting — comments above each key explaining what it does.
- Image references use the form `<registry>/<name>:<daemon>-<version>` (e.g. `bitcoin-daemon-29.3`).

## Git workflow

- Branch prefixes: `feat/`, `fix/`, `chore/`, `build/` (for chain version bumps).
- MRs target `master`.
- For chain-version bumps: title format `chore(<chain>): bump <daemon> to v<version>`.
- Image hashes: CI only builds and pushes images, it never writes `values.yaml`. Set `image.hash` by hand in the chart MR to the digest of the image published by the merged `ci/*` MR (see "Bumping a chain daemon").

## Boundaries (do NOT touch)

- **`<chain>-daemon/charts/`** — vendored chart deps populated by `helm dependencies update`. Don't hand-edit.
- **Image hashes in `values.yaml`** — never leave empty (the template renders `image@sha256:` and the pod fails to pull); only set them to a digest that is already published.
- **Generated `requirements.lock` / `Chart.lock`** — output of `helm dependencies update`.

## Common patterns

- **Bumping a chain daemon** (two MRs, in order; for images built here under `ci/images/<name>/`):
  1. **MR 1 — build (`ci/*` only):** update `ci/images/<name>/version` (and the `Dockerfile` if the source pin changes). Do **not** touch the chart in the same MR: `templates/deployment.yaml` pins `image.name:image.tag@sha256:image.hash`, so a values change that references a tag which is not published yet fails at deploy time. Merging MR 1 builds and publishes `registry.gitlab.com/mayachain/devops/node-launcher:<name>-<version>`.
  2. **MR 2 — deploy (chart only), after MR 1 is merged and the image is published:** update `<chain>-daemon/values.yaml` `image.tag` (always the full `<name>-<new-version>`; most charts render it verbatim with no `appVersion` fallback, and the registry only publishes `<name>-<version>` tags) and `image.hash` (the published image's sha256 digest), and keep `Chart.yaml`'s `appVersion` in sync with the daemon version. Example pair: `931110e0 build(dash): update to 23.1.10` → `cc2a7b93 Update dash-daemon to 23.1.10 (values)`.
  3. Upstream images (e.g. `offchainlabs/nitro-node`, `zfnd/zebra`, `nginx`, `registry.gitlab.com/mayachain/midgard`) have no `ci/` build: bump `values.yaml` directly in one MR.
  4. **Entrypoint flags** live in `ci/images/<name>/scripts/entrypoint.sh` (part of MR 1): check the daemon's release notes for deprecated flags. Major-version bumps frequently retire CLI flags (e.g. Bitcoin Core 28+ removed BDB legacy wallet support, so `-deprecatedrpc=create_bdb` became invalid).
- **Adding a new chain**: copy an existing `<chain>-daemon/` chart, adapt `values.yaml`, write a `start-<chain>.sh`, and add the dependency to `mayanode-stack/Chart.yaml`. Coordinate with `mayachain/mayanode` chain client and `mayachain/midgard` indexing.

## Cross-repo dependencies

- **`mayachain/mayanode`** — when mayanode bumps a chain daemon image (e.g. in `build/docker/docker-compose.yml`), the corresponding `<chain>-daemon` chart here must mirror that bump. Use the bot's cross-repo flow to keep these in sync.
- **`mayachain/midgard`** — chart in `midgard/` references upstream midgard image. Bump together when midgard releases.

## Security-sensitive areas

- **Mnemonic and TSS keyshare scripts** (`scripts/mnemonic.sh`, `scripts/recover-keyshares.sh`) — handle secret material. Don't add logging that could leak.
- **Bifrost chart values** — RPC endpoints and chain client config. Wrong endpoints break observation.
- **Gateway** — public-facing, exposed to the internet. Be careful with port/auth changes.

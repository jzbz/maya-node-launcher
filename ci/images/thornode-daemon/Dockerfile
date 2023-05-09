FROM registry.gitlab.com/thorchain/thornode:chaosnet-multichain-1.109.0@sha256:028e9f5ce2eda37a5a72b3ee9d754d4e329a0f4d6bdb9ad5dbefb1d2d895eb65

COPY scripts/app.toml  /scripts
COPY scripts/fullnode.sh /scripts

CMD ["/scripts/fullnode.sh"]
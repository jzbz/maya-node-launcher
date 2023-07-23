FROM registry.gitlab.com/thorchain/thornode:mainnet-1.116.0@sha256:58df167b2c515a0cf4f4093ca27ca49d85cd1201801f9baa3ffcdafaaa138bcb

COPY scripts/app.toml  /scripts
COPY scripts/fullnode.sh /scripts

CMD ["/scripts/fullnode.sh"]

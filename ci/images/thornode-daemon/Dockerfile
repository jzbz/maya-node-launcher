FROM registry.gitlab.com/thorchain/thornode:chaosnet-multichain-1.111.1@sha256:8df1b5f71beb594d70f7205e20dd90ad758ff2aee96d6bb39a281aeebf37ac58

COPY scripts/app.toml  /scripts
COPY scripts/fullnode.sh /scripts

CMD ["/scripts/fullnode.sh"]

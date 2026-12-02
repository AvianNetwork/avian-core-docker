#!/bin/sh
# Starts aviand with a configuration written from the environment at each start.
#
# The settings the container depends on (network, ports, binds, RPC and Web UI credentials) go
# into avian.conf, which is rewritten every time. Everything else belongs in user.conf, which
# is created once with a few defaults and then left to the user. avian.conf is the default
# name, so avian-cli in the container finds the RPC settings without being told.
set -eu

DATA="${AVIAN_DATA:-/data/avian}"
NETWORK="${AVIAN_NETWORK:-main}"
P2P_PORT="${P2P_PORT:-7895}"
RPC_PORT="${RPC_PORT:-7896}"
WEBUI_PORT="${WEBUI_PORT:-7897}"

: "${RPC_USER:?RPC_USER is not set}"
: "${RPC_PASS:?RPC_PASS is not set}"

mkdir -p "${DATA}"

if [ ! -f "${DATA}/user.conf" ]; then
    cat > "${DATA}/user.conf" <<'END'
# Your own settings. The container writes avian.conf at each start and reads this file
# from it; do not repeat the chain, port, bind, rpc* or webui* settings here.

# Memory for the UTXO cache, in MiB. Raise it on a device with more memory to sync faster.
dbcache=1000
END
fi

umask 077
conf="${DATA}/avian.conf"
{
    echo "# Written by the container at each start. Changes here are lost; use user.conf."
    echo "chain=${NETWORK}"
    echo "server=1"
    echo "printtoconsole=1"
    echo "rpcallowip=127.0.0.1"
    if [ -n "${RPC_ALLOW:-}" ]; then echo "rpcallowip=${RPC_ALLOW}"; fi
    echo "rpcuser=${RPC_USER}"
    echo "rpcpassword=${RPC_PASS}"
    if [ -n "${WEBUI_PASSWORD:-}" ]; then
        echo "webui=1"
        echo "webuibind=0.0.0.0"
        echo "webuiport=${WEBUI_PORT}"
        echo "webuipassword=${WEBUI_PASSWORD}"
        # Behind a proxy that keeps the browser's Host header (Umbrel's app gateway does)
        if [ -n "${WEBUI_ALLOW_HOST:-}" ]; then echo "webuiallowhost=${WEBUI_ALLOW_HOST}"; fi
    fi
    echo "includeconf=user.conf"
    echo
    # Settings that apply to one network only belong in that network's section
    echo "[${NETWORK}]"
    echo "port=${P2P_PORT}"
    echo "bind=0.0.0.0:${P2P_PORT}"
    echo "rpcport=${RPC_PORT}"
    echo "rpcbind=0.0.0.0"
} > "${conf}"

# aviand handles SIGTERM itself and flushes its databases; tini passes the signal on
exec aviand -datadir="${DATA}" "$@"

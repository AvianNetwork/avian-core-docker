#!/bin/sh
# Starts aviand with a configuration written from the environment at each start.
#
# The settings the container depends on (network, ports, binds, RPC and Web UI credentials) go
# into avian.conf, which is rewritten every time. Everything else belongs in user.conf, which
# is created once with a few defaults and then left to the user. avian.conf is the default
# name, so avian-cli in the container finds the RPC settings without being told.
#
# A settings page can write SETTINGS_FILE and stop the node over RPC: aviand is then started
# again with the new settings. Stopping the container still stops it for good.
set -eu

DATA="${AVIAN_DATA:-/data/avian}"
NETWORK="${AVIAN_NETWORK:-main}"
P2P_PORT="${P2P_PORT:-7895}"
RPC_PORT="${RPC_PORT:-7896}"
WEBUI_PORT="${WEBUI_PORT:-7897}"
SETTINGS_FILE="${SETTINGS_FILE:-/data/settings/settings.conf}"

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

write_conf() {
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
        # Stratum v2 Template Provider for mining apps. It has no password: whoever reaches the
        # port can use it, so it is only switched on with SV2_ALLOW naming who may.
        if [ -n "${SV2_ALLOW:-}" ]; then
            echo "sv2=1"
            echo "sv2allowip=${SV2_ALLOW}"
            for algo in ${SV2_ALGOS:-x16rt minotaurx}; do echo "sv2powalgo=${algo}"; done
        fi
        # From the settings page. Only these keys with whole-number values are taken; being
        # read before user.conf, they win over the same keys there.
        if [ -f "${SETTINGS_FILE}" ]; then
            echo "# From ${SETTINGS_FILE}"
            grep -E '^(listen|maxconnections|maxuploadtarget|blocksonly|dbcache|maxmempool|txindex)=[0-9]{1,6}$' \
                "${SETTINGS_FILE}" || true
        fi
        echo "includeconf=user.conf"
        echo
        # Settings that apply to one network only belong in that network's section
        echo "[${NETWORK}]"
        echo "port=${P2P_PORT}"
        # aviand refuses to start with a bind and listen=0, so no bind when the settings page
        # turns incoming connections off
        if ! { [ -f "${SETTINGS_FILE}" ] && grep -qx 'listen=0' "${SETTINGS_FILE}"; }; then
            echo "bind=0.0.0.0:${P2P_PORT}"
        fi
        echo "rpcport=${RPC_PORT}"
        echo "rpcbind=0.0.0.0"
        if [ -n "${SV2_ALLOW:-}" ]; then echo "sv2bind=0.0.0.0${SV2_PORT:+:${SV2_PORT}}"; fi
    } > "${conf}"
}

# aviand handles SIGTERM itself and flushes its databases; the trap passes the signal on
stopping=0
pid=
trap 'stopping=1; if [ -n "${pid}" ]; then kill -TERM "${pid}" 2>/dev/null || true; fi' TERM INT

while :; do
    write_conf
    aviand -datadir="${DATA}" "$@" &
    pid=$!
    # A trapped signal ends wait early; wait again until aviand itself has exited
    status=0
    wait "${pid}" || status=$?
    while kill -0 "${pid}" 2>/dev/null; do
        status=0
        wait "${pid}" || status=$?
    done
    pid=
    # Stopped by the container, or failed: leave it to Docker's restart policy
    if [ "${stopping}" = 1 ] || [ "${status}" -ne 0 ]; then exit "${status}"; fi
    # Stopped over RPC (as the settings page does): start again with the current settings.
    # Arguments are for the first start only, so a -reindex is not repeated.
    set --
    echo "aviand stopped; starting it again"
    sleep 2
done

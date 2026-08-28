#!/usr/bin/with-contenv bashio

umask 077

CONFIG_PATH=/data/eufy-security-ws-config.json

if ! bashio::config.has_value 'username' || ! bashio::config.has_value 'password'; then
    bashio::log.fatal "Required parameters username and/or password not set. Starting aborted!"
    exit 1
fi

PORT_OPTION=""
if bashio::config.has_value 'port'; then
    PORT_OPTION="--port $(bashio::config 'port')"
fi

DEBUG_OPTION=""
if bashio::config.true 'debug'; then
    DEBUG_OPTION="-v"
fi

IPV4_FIRST_NODE_OPTION=""
if bashio::config.true 'ipv4first'; then
    IPV4_FIRST_NODE_OPTION="--dns-result-order=ipv4first"
fi

OPTIONS_JSON="$(bashio::app.config)"

if ! JSON_STRING="$(jq -e '
    (
      {
        username: .username,
        password: .password,
        persistentDir: "/data",
        country: (.country // "US"),
        eventDurationSeconds: (.event_duration // 10),
        pollingIntervalMinutes: (.polling_interval // 10),
        acceptInvitations: (
          if .accept_invitations == null then true else .accept_invitations end
        ),
        snapshotCache: (
          if .snapshot_cache == null then true else .snapshot_cache end
        ),
        enableEmbeddedPKCS1Support: true
      }
      + (if ((.trusted_device_name // "") | length) > 0 then {
          trustedDeviceName: .trusted_device_name
        } else {} end)
      + (if ((.stations // []) | length) > 0 then {
          stationIPAddresses: (
            .stations
            | map({key: .serial_number, value: .ip_address})
            | from_entries
          )
        } else {} end)
    )' <<<"$OPTIONS_JSON")"; then
    bashio::log.fatal "Unable to generate the eufy-security-ws configuration from the add-on options."
    exit 1
fi

echo "$JSON_STRING" > "$CONFIG_PATH"
chmod 0600 "$CONFIG_PATH"
# No --security-revert=CVE-2023-46809: Node 24 dropped that revert token and
# aborts on startup if it's passed. eufy-security-ws@3.0.1 instead defaults
# config.enableEmbeddedPKCS1Support=true, so eufy-security-client uses its
# pure-JS PKCS#1 v1.5 path and the P2P RSA handshake keeps working.
# See bropat/eufy-security-ws#564.
exec /usr/bin/node $IPV4_FIRST_NODE_OPTION /usr/src/app/node_modules/eufy-security-ws/dist/bin/server.js --host 0.0.0.0 --config "$CONFIG_PATH" $DEBUG_OPTION $PORT_OPTION

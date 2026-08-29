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

OPTIONS_JSON="$(bashio::addon.config)"

if ! JSON_STRING="$(jq -e '
    def decode_json_string:
      . as $value
      | if type == "string" then
          try fromjson catch $value
        else
          .
        end;

    def station_list:
      decode_json_string
      | if . == null or . == "" then
          []
        elif type == "array" then
          map(decode_json_string)
        elif type == "object" then
          [.]
        else
          error("stations must be a list of station objects")
        end;

    . as $options
    | (($options.stations // []) | station_list) as $stations
    | (
      {
        username: $options.username,
        password: $options.password,
        persistentDir: "/data",
        country: ($options.country // "US"),
        eventDurationSeconds: ($options.event_duration // 10),
        pollingIntervalMinutes: ($options.polling_interval // 10),
        acceptInvitations: (
          if $options.accept_invitations == null then
            true
          else
            $options.accept_invitations
          end
        ),
        snapshotCache: (
          if $options.snapshot_cache == null then
            true
          else
            $options.snapshot_cache
          end
        ),
        enableEmbeddedPKCS1Support: true
      }
      + (if (($options.trusted_device_name // "") | length) > 0 then {
          trustedDeviceName: $options.trusted_device_name
        } else {} end)
      + (if ($stations | length) > 0 then {
          stationIPAddresses: (
            $stations
            | map(
                if type != "object" then
                  error("each stations entry must be an object")
                elif (.serial_number | type) != "string"
                  or (.ip_address | type) != "string" then
                  error("each stations entry must contain serial_number and ip_address strings")
                else
                  {key: .serial_number, value: .ip_address}
                end
              )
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

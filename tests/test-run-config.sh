#!/usr/bin/env bash

set -euo pipefail

run_case() {
    local name="$1"
    local options_json="$2"
    local expected_filter="$3"
    local config_path
    local invocation_path

    config_path="$(mktemp "/tmp/eufy-mega-ws-${name}.XXXXXX.json")"
    invocation_path="$(mktemp "/tmp/eufy-mega-ws-${name}.XXXXXX.invocation")"
    trap 'rm -f "$config_path" "$invocation_path"' RETURN

    (
        TEST_OPTIONS_JSON="$options_json"

        # Return the complete object exactly as Bashio 0.17's add-on API does.
        # Deliberately do not mock bashio::app.config; the base image does not
        # provide that newer namespace.
        function bashio::addon.config() {
            printf '%s' "$TEST_OPTIONS_JSON"
        }

        # Reproduce the scalar behavior needed by run.sh. In particular, Bashio
        # renders an empty array as an empty string; run.sh must not depend on an
        # array being returned here.
        function bashio::config() {
            jq -r --arg key "$1" '
                .[$key] as $value
                | if $value == null then "null"
                  elif ($value | type) == "array" then
                    if $value == [] then empty else $value[] end
                  else $value
                  end
            ' <<<"$TEST_OPTIONS_JSON"
        }

        function bashio::config.has_value() {
            local value
            value="$(bashio::config "$1")"
            [[ "$value" != "null" && -n "$value" ]]
        }

        function bashio::config.true() {
            [[ "$(bashio::config "$1")" == "true" ]]
        }

        function bashio::log.fatal() {
            printf 'fatal: %s\n' "$*" >&2
            return 1
        }

        # Capture the final server invocation instead of replacing this test process.
        function exec() {
            printf '%s\n' "$*" > "$invocation_path"
        }

        source <(sed "s#^CONFIG_PATH=.*#CONFIG_PATH=${config_path}#" eufy-mega-ws/run.sh)
    )

    jq -e "$expected_filter" "$config_path" >/dev/null
    test "$(stat -c '%a' "$config_path")" = "600"
    grep -q -- '--config' "$invocation_path"
}

EMPTY_STATIONS_OPTIONS='{
  "username": "test@example.com",
  "password": "secret",
  "country": "US",
  "port": 3000,
  "polling_interval": 5,
  "accept_invitations": false,
  "debug": false,
  "ipv4first": false,
  "event_duration": 10,
  "snapshot_cache": false,
  "stations": []
}'

run_case \
    "empty-stations" \
    "$EMPTY_STATIONS_OPTIONS" \
    '
      .username == "test@example.com"
      and .password == "secret"
      and .country == "US"
      and .eventDurationSeconds == 10
      and .pollingIntervalMinutes == 5
      and .acceptInvitations == false
      and .snapshotCache == false
      and .enableEmbeddedPKCS1Support == true
      and (has("trustedDeviceName") | not)
      and (has("stationIPAddresses") | not)
    '

MULTIPLE_STATIONS_OPTIONS='{
  "username": "test@example.com",
  "password": "secret",
  "country": "US",
  "port": 3000,
  "polling_interval": 5,
  "accept_invitations": true,
  "debug": true,
  "ipv4first": true,
  "event_duration": 10,
  "snapshot_cache": true,
  "trusted_device_name": "HA Mega",
  "stations": [
    {"serial_number": "T8030ABC", "ip_address": "192.168.1.10"},
    {"serial_number": "T8030XYZ", "ip_address": "192.168.1.11"}
  ]
}'

run_case \
    "multiple-stations" \
    "$MULTIPLE_STATIONS_OPTIONS" \
    '
      .acceptInvitations == true
      and .snapshotCache == true
      and .trustedDeviceName == "HA Mega"
      and .stationIPAddresses.T8030ABC == "192.168.1.10"
      and .stationIPAddresses.T8030XYZ == "192.168.1.11"
      and (.stationIPAddresses | length) == 2
    '

ENCODED_STATIONS_OPTIONS='{
  "username": "test@example.com",
  "password": "secret",
  "country": "US",
  "port": 3000,
  "polling_interval": 5,
  "accept_invitations": true,
  "debug": false,
  "ipv4first": false,
  "event_duration": 10,
  "snapshot_cache": true,
  "stations": [
    "{\"serial_number\":\"T8030STR\",\"ip_address\":\"192.168.1.12\"}"
  ]
}'

run_case \
    "encoded-stations" \
    "$ENCODED_STATIONS_OPTIONS" \
    '
      .stationIPAddresses.T8030STR == "192.168.1.12"
      and (.stationIPAddresses | length) == 1
    '

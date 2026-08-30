# Changelog

## 3.1.0-mega.4 — 2026-08-29

- Waited for the legacy email-code request to finish before evaluating the
  hybrid connection state, preventing an empty camera inventory after Mega
  authentication succeeds.
- Added regression coverage for asynchronous legacy 2FA challenge ordering.

## 3.1.0-mega.3 — 2026-08-28

- Restored compatibility with the Bashio 0.17 API bundled in the Home Assistant
  3.23 base image by using `bashio::addon.config`.
- Accepted both station objects and JSON-encoded station objects while producing
  the server's `stationIPAddresses` map.
- Added regression coverage for the bundled Bashio namespace and encoded station
  entries.

## 3.1.0-mega.2 — 2026-08-28

- Fixed add-on startup when the optional `stations` list is empty.
- Read structured options from the Supervisor as a single JSON object so empty and
  multi-entry lists are handled correctly.
- Preserved explicit `false` values for invitation acceptance and snapshot caching.

## 3.1.0-mega.1 — 2026-08-22

- Built the unmodified `eufy-security-ws` 3.1.0 tag with WebSocket schema 21.
- Vendored upstream `eufy-security-client` 4.1.1 as the identifiable local build
  `4.1.1-mega.1`.
- Added one-time Mega ECDH identity recovery for response codes 4404 and 4416.
- Persisted refreshed Mega identity data after successful FCM registration.
- Added bounded push-thumbnail retries for S3 visibility races.
- Added optional persistent last-event snapshot cache, enabled by default in this add-on.
- Redacted signed query parameters from final image-fetch errors.
- Updated packaging for Home Assistant's post-2026.04 local app build format.

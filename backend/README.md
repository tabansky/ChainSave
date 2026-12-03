# Backend

Axum + Tokio + SQLx service for the Private Saved Messages relay, control plane,
and pairing sessions. One binary, one PostgreSQL database; request bodies are
never logged.

## Requirements

- Rust `1.100.1` (pinned by `rust-toolchain.toml`)
- PostgreSQL 17 (the compose file starts it)

## Run

```bash
cd backend
docker compose up -d db
export DATABASE_URL=postgres://chainsave:chainsave@localhost:5432/chainsave
RUSTUP_TOOLCHAIN=1.100.1 cargo run
```

Migrations under `migrations/` run at startup. `GET /healthz` returns `ok` when
the listener is up.

## Test

```bash
cd backend
docker compose up -d db
export DATABASE_URL=postgres://chainsave:chainsave@localhost:5432/chainsave
RUSTUP_TOOLCHAIN=1.100.1 cargo fmt --check
RUSTUP_TOOLCHAIN=1.100.1 cargo clippy --all-targets -- -D warnings
RUSTUP_TOOLCHAIN=1.100.1 cargo test
```

Integration tests use `#[sqlx::test(migrations = "./migrations")]`, which creates
and drops a temporary database per test; the `chainsave` role must be allowed to
create databases (it is the compose superuser). Shared helpers live in
`tests/common/mod.rs`.

## Configuration

`BIND_ADDR` and the tuning settings are optional and default to the values
below; `DATABASE_URL` is required.

| Variable | Default | Meaning |
|---|---|---|
| `BIND_ADDR` | `0.0.0.0:8080` | Listen address |
| `DATABASE_URL` | required | PostgreSQL connection string |
| `REQUEST_SKEW_SECONDS` | `300` | Allowed signed-request clock skew |
| `NONCE_TTL_SECONDS` | `600` | Replay-protection nonce lifetime |
| `CHANGE_MAX_BYTES` | `16777216` | Largest relay change set |
| `SPACE_QUOTA_BYTES` | `1073741824` | Stored change bytes per space |
| `PAIRING_CODE_TTL_SECONDS` | `600` | One-time pairing code lifetime |
| `PAIRING_SESSION_TTL_SECONDS` | `3600` | Pairing session lifetime |
| `SNAPSHOT_CHUNK_BYTES` | `1048576` | Snapshot chunk size |
| `SNAPSHOT_MAX_BYTES` | `536870912` | Snapshot bytes per session |
| `PAIRING_CREATE_LIMIT` | `30` | Session creates per client per window |
| `PAIRING_JOIN_FAILED_LIMIT` | `20` | Failed joins per process per window |
| `PAIRING_RATE_WINDOW_SECONDS` | `60` | Rate-limit window |

## Authentication

Authenticated routes require four headers signed with the device's Ed25519 key:

```text
X-PSM-Device:    <device id>
X-PSM-Timestamp: <unix milliseconds>
X-PSM-Nonce:     <unique nonce>
X-PSM-Signature: <base64 Ed25519 signature>
```

The signed message is, byte for byte:

```text
METHOD
PATH_AND_QUERY
SHA256_HEX(body)
TIMESTAMP
NONCE
```

The first line is the uppercase HTTP method, the second is the path with query
string, and `SHA256_HEX` is lowercase hex. Nonces are stored and rejected on
replay; timestamps outside the configured skew are rejected.

## API surface

Errors are always `{"error":"<code>"}`. Public routes need no signature.

### Health and control plane

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/healthz` | — | Liveness |
| POST | `/v1/spaces` | — | Create a space from an owner-signed admin root cert (idempotent) |
| GET | `/v1/spaces/{spaceId}` | — | Space owner key, epoch, head sequence, schema version |
| GET | `/v1/spaces/{spaceId}/devices` | admin | Device roster |
| POST | `/v1/spaces/{spaceId}/devices` | admin | Register a device, key envelope, and cursor |
| GET | `/v1/spaces/{spaceId}/key-envelopes/{deviceId}` | device | Current-epoch key envelope |
| PUT | `/v1/spaces/{spaceId}/recovery-bundle` | admin | Store the encrypted recovery bundle |
| GET | `/v1/spaces/{spaceId}/recovery-bundle` | admin | Read the encrypted recovery bundle |

`POST /v1/spaces` body: `{spaceId, ownerSignPub, cert}`.
`POST .../devices` body: `{cert, envelope, snapshotSeq}`.
`PUT .../recovery-bundle` body: `{ciphertext, version}`.

### Relay

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/v1/relay/{spaceId}/changes` | device | Append a change set (idempotent by `changeId`) |
| GET | `/v1/relay/{spaceId}/changes?since=&limit=` | device | Pull changes after `seq` (default 100, max 200) |
| GET | `/v1/relay/{spaceId}/heads` | device | Space head sequence, hash, epoch, schema |
| POST | `/v1/relay/{spaceId}/acks` | device | ACK a sequence and garbage-collect fully acked changes |

The push body is the encrypted/signed change set
`{spaceId, senderDeviceId, changeId, baseStateHash, newStateHash, createdAt, entities, manifestDelta, blobs, signature, schemaVersion, epoch}`.
Pull returns `{changes: [{seq, payload}]}`; ACK takes `{seq}` and returns 204.

### Pairing

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/v1/pairing/sessions` | — | Create a session and one-time code |
| GET | `/v1/pairing/sessions/{pairingId}` | pairing id | Target polls session state |
| DELETE | `/v1/pairing/sessions/{pairingId}/target` | pairing id | Target cancels |
| POST | `/v1/pairing/sessions/join` | device admin | Join by code |
| GET | `/v1/pairing/sessions/{pairingId}/status` | device | Source polls session state |
| DELETE | `/v1/pairing/sessions/{pairingId}` | device | Source cancels |
| PUT | `/v1/pairing/sessions/{pairingId}/probe/source` | device | Store the source SAS probe |
| PUT | `/v1/pairing/sessions/{pairingId}/probe/target` | pairing id | Store the target SAS probe |
| POST | `/v1/pairing/sessions/{pairingId}/authorize` | device | Register the target device and its envelope |

Create body: `{deviceId, deviceSignPub, deviceWrapPub, ephemeralPub, deviceName?, platform?}`
and returns `{pairingId, code, expiresAt}`. Join body: `{code, ephemeralPub}`.
Probe body: `{probe}` (base64, at most 512 bytes). Authorize body:
`{cert, envelope, snapshotSeq}`. Codes are one-time, uppercased, and dashes and
spaces are ignored.

### Snapshot staging

| Method | Path | Auth | Purpose |
|---|---|---|---|
| PUT | `/v1/pairing/sessions/{pairingId}/snapshot/chunks/{index}` | source device | Upload the next ordered chunk (`application/octet-stream`) |
| GET | `/v1/pairing/sessions/{pairingId}/snapshot/chunks/{index}` | target device | Download a chunk |
| POST | `/v1/pairing/sessions/{pairingId}/snapshot/finalize` | source device | Publish the manifest |
| GET | `/v1/pairing/sessions/{pairingId}/snapshot` | target device | Read the manifest |
| POST | `/v1/pairing/sessions/{pairingId}/snapshot/complete` | target device | Finish pairing and delete staged chunks |

Finalize body:
`{chunkCount, plaintextDigest, snapshot: {seq, epoch, schemaVersion, stateHash}}`.

## Status codes

| Status | Error code | Meaning |
|---|---|---|
| 400 | `bad_request` | Malformed body, certificate, key, or code |
| 401 | `unauthorized` | Missing/bad signature, clock skew, replayed nonce |
| 403 | `forbidden` | Authenticated device lacks access or admin rights |
| 404 | `not_found` | Unknown, expired, or already-used resource |
| 409 | `conflict` | State or ordering conflict |
| 413 | `payload_too_large` | Body or field over its limit |
| 429 | `rate_limited` | Pairing create or failed-join limit reached |
| 507 | `quota_exceeded` | Space or snapshot quota exceeded |
| 500 | `internal` | Database or unexpected failure |

## Hardening

- Body limits: control-plane 64 KiB (an early `Content-Length` check plus a
  `DefaultBodyLimit` on the JSON extractor), pairing 64 KiB, relay
  `CHANGE_MAX_BYTES`, snapshot chunk size + 4 KiB. Oversized bodies return
  JSON 413, including chunked control-plane requests without `Content-Length`
  once authentication has completed.
- Signature verification needs the body before it can check the signature, so
  authenticated routes buffer up to 32 MiB first; a body over 32 MiB returns
  400 (`bad_request`), not 413, and the 64 KiB extractor limit applies only
  after authentication succeeds.
- The tracing layer records method, path, status, and latency only; request
  bodies and auth headers are never logged.
- Pairing creates are limited per client IP (one global counter when the
  connection address is unavailable) and failed joins per process; both use a
  fixed window of `PAIRING_RATE_WINDOW_SECONDS`.
- The cleanup loop runs at startup and every 5 minutes, deleting expired nonces,
  expired pairing sessions, and provisional target devices.

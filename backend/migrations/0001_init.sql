CREATE TABLE spaces (
  space_id text PRIMARY KEY,
  owner_sign_pub bytea NOT NULL,
  epoch bigint NOT NULL DEFAULT 0,
  head_seq bigint NOT NULL DEFAULT 0,
  head_state_hash text,
  head_epoch bigint NOT NULL DEFAULT 0,
  head_schema_version int NOT NULL DEFAULT 1,
  quota_bytes bigint NOT NULL,
  used_bytes bigint NOT NULL DEFAULT 0,
  retired_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE devices (
  space_id text NOT NULL REFERENCES spaces (space_id),
  device_id text NOT NULL,
  sign_pub bytea NOT NULL,
  wrap_pub bytea NOT NULL,
  name text,
  platform text,
  cert jsonb NOT NULL,
  revoked_at timestamptz,
  last_seen timestamptz,
  PRIMARY KEY (space_id, device_id),
  UNIQUE (device_id)
);

CREATE TABLE recovery_bundles (
  space_id text PRIMARY KEY REFERENCES spaces (space_id),
  ciphertext bytea NOT NULL,
  version int NOT NULL DEFAULT 1,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE key_envelopes (
  space_id text NOT NULL REFERENCES spaces (space_id),
  epoch bigint NOT NULL,
  device_id text NOT NULL,
  envelope bytea NOT NULL,
  PRIMARY KEY (space_id, epoch, device_id)
);

CREATE TABLE request_nonces (
  device_id text NOT NULL,
  nonce text NOT NULL,
  expires_at timestamptz NOT NULL,
  PRIMARY KEY (device_id, nonce)
);

CREATE TABLE changes (
  space_id text NOT NULL REFERENCES spaces (space_id),
  change_seq bigint NOT NULL,
  change_id text NOT NULL,
  sender_device_id text NOT NULL,
  epoch bigint NOT NULL,
  payload jsonb NOT NULL,
  payload_size int NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (space_id, change_seq),
  UNIQUE (space_id, change_id)
);

CREATE TABLE device_cursors (
  space_id text NOT NULL,
  device_id text NOT NULL,
  last_pulled_seq bigint NOT NULL DEFAULT 0,
  last_ack_seq bigint NOT NULL DEFAULT 0,
  state_hash text,
  epoch bigint NOT NULL DEFAULT 0,
  last_seen timestamptz,
  last_ack_at timestamptz,
  PRIMARY KEY (space_id, device_id)
);

CREATE TABLE pairing_sessions (
  pairing_id uuid PRIMARY KEY,
  code_hash bytea UNIQUE,
  state text NOT NULL,
  target_device_id text NOT NULL,
  target_sign_pub bytea NOT NULL,
  target_wrap_pub bytea NOT NULL,
  target_ephemeral_pub bytea NOT NULL,
  target_name text,
  target_platform text,
  space_id text REFERENCES spaces (space_id),
  source_device_id text,
  source_ephemeral_pub bytea,
  source_probe bytea,
  target_probe bytea,
  target_cert jsonb,
  snapshot_seq bigint,
  snapshot_chunk_count int,
  snapshot_plaintext_digest text,
  snapshot_epoch bigint,
  snapshot_schema_version int,
  snapshot_state_hash text,
  snapshot_bytes bigint NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL
);

CREATE TABLE snapshot_chunks (
  pairing_id uuid NOT NULL REFERENCES pairing_sessions (pairing_id) ON DELETE CASCADE,
  chunk_index int NOT NULL,
  data bytea NOT NULL,
  size_bytes int NOT NULL,
  PRIMARY KEY (pairing_id, chunk_index)
);

CREATE INDEX request_nonces_expires_idx ON request_nonces (expires_at);
CREATE INDEX pairing_sessions_expires_idx ON pairing_sessions (expires_at);

ALTER TABLE pairing_sessions ADD CONSTRAINT pairing_state_check
  CHECK (state IN ('created','joined','probes_ready','authorized','ready','complete','cancelled'));

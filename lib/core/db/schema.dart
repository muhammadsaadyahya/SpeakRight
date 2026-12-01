/// On-device SQLite schema, version 1 (TRD §9). Plain SQL, no codegen.
///
/// Conventions (and why):
/// - ids are UUID v4 strings: rows made on different devices never collide
///   when cloud sync (Pro) arrives.
/// - user_id (NULL = local only), synced (0 = not uploaded) and updated_at
///   on every synced table: cloud sync needs no schema migration later.
/// - Complex results are JSON text columns: the report shape will evolve,
///   and we never query inside them.
/// - Times are Unix milliseconds.
/// - API keys are NEVER stored here (they live in flutter_secure_storage).
library;

const int schemaVersion = 2;

/// Version 2 (2026-12-02, owner-approved): Technical prep mastery. One row per spoken
/// answer to a technical question; a topic's weak/good/strong status is computed from
/// each question's LATEST attempt (no stored summary to keep in sync).
const List<String> schemaV2 = [
  '''
CREATE TABLE topic_attempts (
  id              TEXT PRIMARY KEY,
  user_id         TEXT,
  synced          INTEGER NOT NULL DEFAULT 0,
  created_at      INTEGER NOT NULL,
  updated_at      INTEGER NOT NULL,
  area_id         TEXT NOT NULL,
  topic_id        TEXT NOT NULL,
  question_id     TEXT NOT NULL,
  depth           TEXT NOT NULL,
  score           REAL NOT NULL,
  rating          TEXT NOT NULL,
  transcript_text TEXT,
  result_json     TEXT
)''',
  'CREATE INDEX idx_topic_attempts ON topic_attempts(area_id, topic_id, question_id, created_at)',
];

const List<String> schemaV1 = [
  '''
CREATE TABLE sessions (
  id              TEXT PRIMARY KEY,
  user_id         TEXT,
  synced          INTEGER NOT NULL DEFAULT 0,
  created_at      INTEGER NOT NULL,
  updated_at      INTEGER NOT NULL,
  role            TEXT NOT NULL,
  level           TEXT NOT NULL,
  length_min      INTEGER NOT NULL,
  status          TEXT NOT NULL,
  ended_at        INTEGER,
  engine_state    TEXT,
  overall_score   REAL,
  answer_score    REAL,
  delivery_score  REAL,
  confidence_score REAL,
  report_json     TEXT,
  prompt_version  TEXT
)''',
  '''
CREATE TABLE turns (
  id               TEXT PRIMARY KEY,
  session_id       TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
  user_id          TEXT,
  synced           INTEGER NOT NULL DEFAULT 0,
  created_at       INTEGER NOT NULL,
  updated_at       INTEGER NOT NULL,
  idx              INTEGER NOT NULL,
  kind             TEXT NOT NULL,
  question_text    TEXT NOT NULL,
  question_type    TEXT,
  audio_path       TEXT,
  audio_deleted_at INTEGER,
  duration_ms      INTEGER,
  transcript_text  TEXT,
  words_json       TEXT,
  segments_json    TEXT,
  acoustic_json    TEXT,
  latency_ms       INTEGER,
  timings_json     TEXT
)''',
  'CREATE INDEX idx_turns_session ON turns(session_id, idx)',
  '''
CREATE TABLE retries (
  id               TEXT PRIMARY KEY,
  turn_id          TEXT NOT NULL REFERENCES turns(id) ON DELETE CASCADE,
  user_id          TEXT,
  synced           INTEGER NOT NULL DEFAULT 0,
  created_at       INTEGER NOT NULL,
  updated_at       INTEGER NOT NULL,
  audio_path       TEXT,
  audio_deleted_at INTEGER,
  transcript_text  TEXT,
  result_json      TEXT
)''',
  'CREATE INDEX idx_retries_turn ON retries(turn_id, created_at)',
  '''
CREATE TABLE settings (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
)''',
];

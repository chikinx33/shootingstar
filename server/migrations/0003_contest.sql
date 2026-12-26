CREATE TABLE IF NOT EXISTS contest_scores (
 kind TEXT NOT NULL, round TEXT NOT NULL,
 account TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
 score INTEGER NOT NULL, seconds INTEGER NOT NULL, hull INTEGER NOT NULL,
 at INTEGER NOT NULL, PRIMARY KEY(kind,round,account));
CREATE INDEX IF NOT EXISTS contest_order ON contest_scores(kind,round,score DESC,at);

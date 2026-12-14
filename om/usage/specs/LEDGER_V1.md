# Omega Usage Ledger Specification (V1)

All ledger files live under `<state_dir>/<host>/` as UTF-8 tab-separated (`.tsv`) files with atomic write-and-rename (`<file>.tmp` -> `<file>`) and FNV-1a 64-bit integrity digests (`offset_basis = 14695981039346656037`, `prime = 1099511628211`).

## Files

1. `daily.tsv`
   Header:
   `date_utc\thost\tharness\tmodel\tproject\tsessions\tturns\tinput\tcache_read\tcache_write\toutput\treasoning\ttotal`
2. `sessions.tsv`
   Header:
   `session_id\thost\tharness\tfirst_date\tlast_date\tmodel\tproject\tturns\tinput\tcache_read\tcache_write\toutput\treasoning\ttotal`
3. `serving_daily.tsv`
   Header:
   `date_utc\thost\tserver\tmodel\trequests\tprompt_tokens\treply_tokens\ttotal_tokens`
4. `manifest.tsv`
   Header:
   `version\thost\tupdated_unix\tfiles_scanned\tdaily_rows\tsession_rows\tserving_rows\tdaily_fnv64\tsessions_fnv64\tserving_fnv64`

## Deduplication & Safety Invariants

1. **Claude Code JSONL (`(message.id, requestId)` dedup):** Never trust `stats-cache.json` (which sums un-deduplicated streaming chunks). Take the maximum usage per unique `(message.id, requestId)` pair within a session file.
2. **Codex JSONL (forked-thread inheritance guard):** On the first `token_count` event of a file, if `total_token_usage > last_token_usage`, credit only `last_token_usage` for that initial turn (preventing inherited parent-thread counters from inflating totals) and credit strictly positive cumulative deltas thereafter. Uncached input is `max(0, input - cached_input)`.
3. **Antigravity IDE / CLI (`step_index` dedup):** Deduplicate by `step_index` per conversation transcript.
4. **Cross-host mirror exclusion:** When `host=spark`, strictly skip `chat-transcripts-archive/` and `archive/agent-chats/raw/*/macbook*` so MacBook backups on Spark are never double-counted.
5. **Fail-closed traversal & permissions:** Use `lstat` and `O_NOFOLLOW`; skip symlinks and `chmod 000` / unreadable directories without failing or altering permissions.
6. **Fail-closed verification (`rc=65`):** `verify` recomputes FNV-1a 64-bit hashes of `daily.tsv`, `sessions.tsv`, and `serving_daily.tsv` and refuses any 1-byte mismatch (`rc=65`). `merge` verifies both input directories fail-closed before merging.

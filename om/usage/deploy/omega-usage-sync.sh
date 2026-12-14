#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# omega-usage-sync.sh: Local scan + verified compact TSV sync + fail-closed multi-host merge.
set -eu

umask 077

HOST_OS="$(uname -s)"
if [ "$#" -ge 1 ] && [ -n "${1:-}" ]; then
  HOST="$1"
elif [ "$HOST_OS" = "Darwin" ]; then
  HOST="macbook"
else
  HOST="spark"
fi

HOST="${OMEGA_USAGE_HOST:-$HOST}"
SCAN_HOME="${OMEGA_USAGE_HOME:-$HOME}"
STATE="${OMEGA_USAGE_STATE:-$HOME/.local/state/omega-usage}"
COLLECT="${OMEGA_USAGE_COLLECT:-$HOME/.local/bin/omega-usage-collect}"
SSH_TO="${OMEGA_USAGE_SSH_TIMEOUT:-5}"
SCAN_TO="${OMEGA_USAGE_SCAN_TIMEOUT:-180}"

if [ -n "${OMEGA_USAGE_PEER_NAME:-}" ]; then
  PEER_NAME="$OMEGA_USAGE_PEER_NAME"
elif [ "$HOST" = "macbook" ]; then
  PEER_NAME="spark"
else
  PEER_NAME="macbook"
fi

if [ "${OMEGA_USAGE_PEER_SSH+set}" = "set" ]; then
  PEER_SSH="$OMEGA_USAGE_PEER_SSH"
elif [ "$HOST" = "macbook" ]; then
  PEER_SSH="spark"
else
  PEER_SSH=""
fi

[ -x "$COLLECT" ] || { echo "ERROR: collector not executable at $COLLECT" >&2; exit 2; }

mkdir -p "$STATE/local" "$STATE/peers" "$STATE/merged"

run_to() {
  sec="$1"
  shift
  if command -v timeout >/dev/null 2>&1; then
    timeout --kill-after=10s "$sec" "$@"
  else
    "$@"
  fi
}

# 1. Local scan + fail-closed verify + atomic swap
rm -rf "$STATE/local.new" "$STATE/local.old"
mkdir -p "$STATE/local.new"
run_to "$SCAN_TO" "$COLLECT" scan --host "$HOST" --root "$SCAN_HOME" --out "$STATE/local.new"
"$COLLECT" verify "$STATE/local.new" >/dev/null
if [ -d "$STATE/local" ]; then
  mv "$STATE/local" "$STATE/local.old"
fi
mv "$STATE/local.new" "$STATE/local"
rm -rf "$STATE/local.old"

# 2. Optional SSH compact TSV sync (MacBook pushes verified local, pulls verified Spark)
if [ -n "$PEER_SSH" ]; then
  SSH_OPTS="-o ConnectTimeout=$SSH_TO -o BatchMode=yes -o StrictHostKeyChecking=accept-new"
  SYNC_OK=1
  if ! ssh $SSH_OPTS "$PEER_SSH" "mkdir -p ~/.local/state/omega-usage/peers/$HOST.incoming ~/.local/state/omega-usage/peers/$HOST && chmod 700 ~/.local/state/omega-usage ~/.local/state/omega-usage/peers" 2>/dev/null; then
    SYNC_OK=0
  fi
  if [ "$SYNC_OK" -eq 1 ]; then
    if scp -q $SSH_OPTS "$STATE/local/"*.tsv "$PEER_SSH:~/.local/state/omega-usage/peers/$HOST.incoming/" 2>/dev/null; then
      ssh $SSH_OPTS "$PEER_SSH" "~/.local/bin/omega-usage-collect verify ~/.local/state/omega-usage/peers/$HOST.incoming >/dev/null && rm -rf ~/.local/state/omega-usage/peers/$HOST.old && mv ~/.local/state/omega-usage/peers/$HOST ~/.local/state/omega-usage/peers/$HOST.old && mv ~/.local/state/omega-usage/peers/$HOST.incoming ~/.local/state/omega-usage/peers/$HOST && rm -rf ~/.local/state/omega-usage/peers/$HOST.old && if [ -f ~/.local/state/omega-usage/local/manifest.tsv ]; then rm -rf ~/.local/state/omega-usage/merged.base ~/.local/state/omega-usage/merged.new ~/.local/state/omega-usage/merged.old && ~/.local/bin/omega-usage-collect merge ~/.local/state/omega-usage/local ~/.local/state/omega-usage/peers/$HOST ~/.local/state/omega-usage/merged.base && if [ -f ~/.local/state/omega-usage/backfill/manifest.tsv ] && ~/.local/bin/omega-usage-collect verify ~/.local/state/omega-usage/backfill >/dev/null 2>&1; then ~/.local/bin/omega-usage-collect merge ~/.local/state/omega-usage/merged.base ~/.local/state/omega-usage/backfill ~/.local/state/omega-usage/merged.new; else mv ~/.local/state/omega-usage/merged.base ~/.local/state/omega-usage/merged.new; fi && rm -rf ~/.local/state/omega-usage/merged.base && ~/.local/bin/omega-usage-collect verify ~/.local/state/omega-usage/merged.new >/dev/null && ( [ ! -d ~/.local/state/omega-usage/merged ] || mv ~/.local/state/omega-usage/merged ~/.local/state/omega-usage/merged.old ) && mv ~/.local/state/omega-usage/merged.new ~/.local/state/omega-usage/merged && rm -rf ~/.local/state/omega-usage/merged.old; fi" 2>/dev/null || echo "WARN: peer remote verify/merge skipped" >&2
    else
      echo "WARN: peer push skipped (offline or unreachable: $PEER_SSH)" >&2
    fi
  else
    echo "WARN: peer sync skipped (offline or unreachable: $PEER_SSH)" >&2
  fi

  rm -rf "$STATE/peers/$PEER_NAME.incoming" "$STATE/peers/$PEER_NAME.old"
  mkdir -p "$STATE/peers/$PEER_NAME.incoming"
  if [ "$SYNC_OK" -eq 1 ] && scp -q $SSH_OPTS "$PEER_SSH:~/.local/state/omega-usage/local/"*.tsv "$STATE/peers/$PEER_NAME.incoming/" 2>/dev/null; then
    if "$COLLECT" verify "$STATE/peers/$PEER_NAME.incoming" >/dev/null 2>&1; then
      if [ -d "$STATE/peers/$PEER_NAME" ]; then
        mv "$STATE/peers/$PEER_NAME" "$STATE/peers/$PEER_NAME.old"
      fi
      mv "$STATE/peers/$PEER_NAME.incoming" "$STATE/peers/$PEER_NAME"
      rm -rf "$STATE/peers/$PEER_NAME.old"
    else
      echo "WARN: peer pull rejected fail-closed (tampered or incomplete manifest)" >&2
      rm -rf "$STATE/peers/$PEER_NAME.incoming"
    fi
  else
    rm -rf "$STATE/peers/$PEER_NAME.incoming"
  fi
fi

# 3. Fail-closed merge of verified local + verified peer + optional verified backfill
rm -rf "$STATE/merged.base" "$STATE/merged.new" "$STATE/merged.old"
mkdir -p "$STATE/merged.base" "$STATE/merged.new"
if [ -f "$STATE/peers/$PEER_NAME/manifest.tsv" ] && "$COLLECT" verify "$STATE/peers/$PEER_NAME" >/dev/null 2>&1; then
  "$COLLECT" merge "$STATE/local" "$STATE/peers/$PEER_NAME" "$STATE/merged.base"
else
  if [ -d "$STATE/peers/$PEER_NAME" ] && [ -f "$STATE/peers/$PEER_NAME/manifest.tsv" ]; then
    echo "WARN: refusing unverified peer ledger at $STATE/peers/$PEER_NAME" >&2
  fi
  cp "$STATE/local/"*.tsv "$STATE/merged.base/"
fi
if [ -f "$STATE/backfill/manifest.tsv" ] && "$COLLECT" verify "$STATE/backfill" >/dev/null 2>&1; then
  "$COLLECT" merge "$STATE/merged.base" "$STATE/backfill" "$STATE/merged.new"
else
  if [ -d "$STATE/backfill" ] && [ -f "$STATE/backfill/manifest.tsv" ]; then
    echo "WARN: refusing unverified backfill ledger at $STATE/backfill" >&2
  fi
  cp "$STATE/merged.base/"*.tsv "$STATE/merged.new/"
fi
rm -rf "$STATE/merged.base"
"$COLLECT" verify "$STATE/merged.new" >/dev/null
if [ -d "$STATE/merged" ]; then
  mv "$STATE/merged" "$STATE/merged.old"
fi
mv "$STATE/merged.new" "$STATE/merged"
rm -rf "$STATE/merged.old"

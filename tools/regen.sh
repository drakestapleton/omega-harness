#!/bin/sh
# regen.sh OMC [OMEGA_MCP]: import the lock and reference from the same MCP release.
# With OMEGA_MCP_PREFIX configured, no arguments select the active release.
# With an explicit compiler, use OMEGA_MCP_REV for staging or default to MCP main.
# Run in a disposable checkout. Exit 2 on a compiler or reference mismatch.
set -eu
if [ "$#" = 0 ]; then
    [ -n "${OMEGA_MCP_PREFIX:-}" ] || { echo "usage: tools/regen.sh OMC [OMEGA_MCP]" >&2; exit 2; }
    active=$(cd "$OMEGA_MCP_PREFIX/current" && pwd -P) || exit 2
    (cd "$active" && sha256sum --strict --quiet -c SHA256SUMS.txt) || exit 2
    OMEGA_MCP_REV=$(cat "$active/REVISION")
    set -- "$active/omc"
fi
omc=$(readlink -f "$1") || exit 2
mcp=${2:-}
forge=https://interplane.io/projects/omega-mcp/repo.git
if [ -z "$mcp" ]; then
    mcp=$forge
fi
[ -f PIN ] && [ -d tools ] || { echo "regen: run in the omega-harness root" >&2; exit 2; }
unset GIT_DIR GIT_NAMESPACE GIT_WORK_TREE
export GIT_TERMINAL_PROMPT=0
tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT
git clone -q --bare "$mcp" "$tmp/mcp" || exit 2
found=$(git --git-dir "$tmp/mcp" rev-parse --verify --end-of-options "${OMEGA_MCP_REV:-refs/heads/main}^{commit}") || exit 2
git --git-dir "$tmp/mcp" show "$found:PIN" > "$tmp/PIN" || exit 2
git --git-dir "$tmp/mcp" show "$found:data/reference.json" > "$tmp/ref.json" || exit 2
want=$(sed -n 's/^omc-sha256 //p' "$tmp/PIN")
got=$(sha256sum "$omc" 2>/dev/null | cut -d' ' -f1)
[ -n "$want" ] && [ "$got" = "$want" ] || { echo "regen: omc sha256 ${got:-unreadable}, MCP wants $want" >&2; exit 2; }
mkdir -p build
for t in jflat guides; do
    "$omc" < "tools/$t.om" > "build/$t" && chmod +x "build/$t" || { echo "regen: tools/$t.om does not compile" >&2; exit 2; }
done
build/jflat < "$tmp/ref.json" > "$tmp/ref.tsv" || exit 2
root=$PWD
(cd "$tmp" && "$root/build/guides" pinof < ref.tsv) ||
    { echo "regen: MCP lock and reference disagree" >&2; exit 2; }
mkdir -p data
cp "$tmp/PIN" PIN
cp "$tmp/ref.tsv" data/reference.tsv
printf 'omega-mcp %s %s data/reference.json sha256 %s\n' "$forge" "$found" "$(sha256sum "$tmp/ref.json" | cut -d' ' -f1)" > data/SOURCE
echo "regen: data/reference.tsv from omega-mcp $found"
git ls-files | build/guides gen

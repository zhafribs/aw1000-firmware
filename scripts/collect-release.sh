#!/usr/bin/env bash
# Collect a finished AW1000 build into out/ with provenance and SHA-256 sums.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$ROOT/out}"
BIN="$ROOT/.upstream/openwrt/bin/targets/qualcommax/ipq807x"
PREFIX=openwrt-qualcommax-ipq807x-arcadyan_aw1000

mkdir -p "$OUT"
find "$OUT" -maxdepth 1 -type f -delete

for f in \
	"$PREFIX-initramfs-uImage.itb" \
	"$PREFIX-squashfs-sysupgrade.bin" \
	"$PREFIX-squashfs-factory.ubi" \
	"$PREFIX.manifest"; do
	[[ -s "$BIN/$f" ]] || { echo "collect-release: missing $BIN/$f" >&2; exit 1; }
	cp -f "$BIN/$f" "$OUT/"
done
for f in "$BIN"/*.buildinfo "$BIN/profiles.json"; do
	[[ -f "$f" ]] && cp -f "$f" "$OUT/"
done

{
	printf 'AW1000 Custom firmware release\n'
	printf 'built_utc: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	printf 'git_commit: %s\n' "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo unknown)"
	if [[ -n "$(git -C "$ROOT" status --porcelain 2>/dev/null)" ]]; then
		printf 'git_dirty: yes\n'
	else
		printf 'git_dirty: no\n'
	fi
	printf '\nupstreams:\n'
	cat "$ROOT/upstream.lock"
	printf '\nartifacts:\n'
	(cd "$OUT" && ls -l "$PREFIX"*)
} >"$OUT/PROVENANCE.txt"

rm -f "$OUT/SHA256SUMS"
(cd "$OUT" && sha256sum -- * >SHA256SUMS)
echo "==> release artifacts in $OUT"
ls -lh "$OUT"

#!/usr/bin/env bash
# Verify a collected AW1000 Custom release directory without touching a router.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$ROOT/out}"
PREFIX=openwrt-qualcommax-ipq807x-arcadyan_aw1000

fail() { echo "verify-release: $*" >&2; exit 1; }

for f in \
	"$PREFIX-initramfs-uImage.itb" \
	"$PREFIX-squashfs-sysupgrade.bin" \
	"$PREFIX-squashfs-factory.ubi" \
	"$PREFIX.manifest" \
	"PROVENANCE.txt" \
	"SHA256SUMS"; do
	[[ -s "$OUT/$f" ]] || fail "missing $OUT/$f"
done

(cd "$OUT" && sha256sum -c SHA256SUMS >/dev/null) || fail "SHA256SUMS mismatch"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
tar -xf "$OUT/$PREFIX-squashfs-sysupgrade.bin" -C "$TMP"
CONTROL="$(find "$TMP" -maxdepth 2 -name CONTROL -type f | head -n1)"
[[ -n "$CONTROL" ]] || fail "sysupgrade image has no CONTROL"
grep -qE '^(BOARD|DEVICE)=.*arcadyan_aw1000' "$CONTROL" || fail "sysupgrade CONTROL is not for arcadyan_aw1000"

for pkg in aw1000-custom aw1000-defaults luci-app-aw1000-modem luci-theme-footstrap nginx-ssl quectel-cm sms-tool tailscale; do
	grep -qE "^${pkg}( |$)" "$OUT/$PREFIX.manifest" || fail "manifest is missing $pkg"
done

echo "verify-release: OK ($OUT)"

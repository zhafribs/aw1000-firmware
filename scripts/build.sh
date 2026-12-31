#!/usr/bin/env bash
# Build AW1000 Custom firmware in an OpenWrt buildbot container.
# On NixOS run:
#   nix shell nixpkgs#podman -c ./scripts/build.sh prepare
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UP="$ROOT/.upstream"
IMAGE="${OPENWRT_BUILD_IMAGE:-ghcr.io/openwrt/buildbot/buildworker-v3.11.8:latest}"
STEP="${1:-prepare}"

case "$STEP" in
	prepare|all|shell|release) ;;
	make) shift ;;
	*) echo "usage: $0 [prepare|all|shell|release|make ...]" >&2; exit 2 ;;
esac

if ! command -v podman >/dev/null 2>&1; then
	echo "podman not found. On NixOS try: nix shell nixpkgs#podman -c $0 $*" >&2
	exit 1
fi

"$ROOT/scripts/fetch-upstreams.sh"

NAME="aw1000-custom-build-$$"
trap 'podman stop -t 10 "$NAME" >/dev/null 2>&1 || true' INT TERM HUP

run() {
	local tty=(-i)
	[[ -t 0 ]] && tty=(-it)
	podman run --rm "${tty[@]}" \
		--name "$NAME" \
		--userns=keep-id \
		--user "$(id -u):$(id -g)" \
		--security-opt label=disable \
		--entrypoint /bin/bash \
		-e HOME=/tmp \
		-e TERM="${TERM:-xterm}" \
		-v "$UP/openwrt:/work/openwrt" \
		-v "$UP/nss-packages:/work/nss-packages:ro" \
		-v "$UP/builder-reference:/work/builder-reference:ro" \
		-v "$UP/aw1000-feed:/work/aw1000-feed:ro" \
		-v "$ROOT:/work/custom:ro" \
		-v "$ROOT/feed:/work/custom-feed:ro" \
		-w /work/openwrt \
		"$IMAGE" "$@"
}

if [[ "$STEP" == "shell" ]]; then
	run
	exit 0
fi
if [[ "$STEP" == "make" ]]; then
	run -c 'make "$@"' make "$@"
	exit $?
fi

run /work/custom/scripts/build-inside.sh "$STEP"

if [[ "$STEP" == "all" || "$STEP" == "release" ]]; then
	mkdir -p "$ROOT/out"
	find "$UP/openwrt/bin/targets/qualcommax/ipq807x" -maxdepth 1 -type f \
		\( -name '*arcadyan_aw1000*' -o -name '*.buildinfo' -o -name 'sha256sums*' \) \
		-exec cp -f {} "$ROOT/out/" \;
	echo "==> images copied to $ROOT/out"
	ls -lh "$ROOT/out"
fi

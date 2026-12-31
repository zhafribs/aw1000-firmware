#!/usr/bin/env bash
# Runs inside the OpenWrt build container.
# Adapted from XT-Martinez/aw1000-feed build/inside.sh (GPL-2.0); see NOTICE.md.
set -euo pipefail

STEP="${1:-prepare}"
CUSTOM=/work/custom
FEED=/work/aw1000-feed
BUILDER=/work/builder-reference
COMMON="$BUILDER/devices/common"

cd /work/openwrt

log() { printf '\n==> %s\n' "$*"; }

# 1. Feeds: OpenWrt defaults + upstream aw1000-feed + our custom feed
log "feeds.conf"
cp feeds.conf.default feeds.conf
COMBINED="$(mktemp)"
cat "$FEED/build/feeds" > "$COMBINED"
grep -vE '^\s*(#|$)' "$CUSTOM/configs/feeds.extra" >> "$COMBINED"
custom=()
while IFS= read -r line; do
	[[ -z "$line" || "$line" == \#* ]] && continue
	fname="$(awk '{print $2}' <<<"$line")"
	furl="$(awk '{print $3}' <<<"$line" | sed 's/[;^].*//')"
	if grep -qE "^src-\S+[[:space:]]+${fname}[[:space:]]" feeds.conf.default; then
		sed -i -E "/^src-\S+[[:space:]]+${fname}[[:space:]]/d" feeds.conf
		if [[ -d "feeds/$fname/.git" ]] && [[ "$(git -C "feeds/$fname" remote get-url origin 2>/dev/null)" != "$furl" ]]; then
			rm -rf "feeds/$fname" "feeds/$fname.tmp"
		fi
	else
		custom+=("$fname")
	fi
	echo "$line" >>feeds.conf
done < "$COMBINED"
rm -f "$COMBINED"
cat feeds.conf

rm -f feeds/*.tmp/info/.files-*
./scripts/feeds update -a
rm -rf package/feeds

for pref in $(grep -vE '^\s*(#|$)' "$FEED/build/feeds.prefer"); do
	log "install ${pref#*/} from ${pref%%/*}"
	./scripts/feeds install -p "${pref%%/*}" "${pref#*/}"
done
for f in "${custom[@]}"; do
	log "install feed $f"
	./scripts/feeds install -a -p "$f"
done
log "install remaining feeds"
./scripts/feeds install -a

for pkg in $(grep -vE '^\s*(#|$)' "$FEED/build/feeds.exclude"); do
	log "exclude $pkg"
	rm -f "package/feeds/$pkg"
done

# 2. Patches: builder + upstream feed + our patches
apply_patches() {
	local p feed
	shopt -s nullglob
	for p in "$1"/*/*.patch; do
		feed="feeds/$(basename "$(dirname "$p")")"
		if patch -p1 -d "$feed" --dry-run --forward <"$p" >/dev/null 2>&1; then
			log "patch $feed: $(basename "$p")"
			patch -p1 -d "$feed" --forward <"$p"
		elif patch -p1 -d "$feed" --dry-run --reverse <"$p" >/dev/null 2>&1; then
			echo "already applied: $(basename "$p")"
		else
			echo "does not apply to $feed: $p" >&2
			exit 1
		fi
	done
	shopt -u nullglob
}
apply_patches "$BUILDER/patches/feeds/ppe-nss"
apply_patches "$FEED/build/patches"
apply_patches "$CUSTOM/patches"

if compgen -G "$FEED/build/patches-nss/*/*.patch" >/dev/null; then
	log "nss feed copy"
	rm feeds/nss
	cp -a /work/nss-packages feeds/nss
	rm -rf feeds/nss/.git
	for p in "$FEED"/build/patches-nss/*/*.patch; do
		pkg="$(basename "$(dirname "$p")")"
		echo "  $pkg: $(basename "$p")"
		cp "$p" "feeds/nss/$pkg/patches/"
	done
fi

apply_openwrt_patches() {
	local p
	shopt -s nullglob
	for p in "$1"/*.patch; do
		if patch -p1 --dry-run --forward <"$p" >/dev/null 2>&1; then
			log "patch openwrt: $(basename "$p")"
			patch -p1 --forward <"$p"
		elif patch -p1 --dry-run --reverse <"$p" >/dev/null 2>&1; then
			echo "already applied: $(basename "$p")"
		else
			echo "does not apply to openwrt: $p" >&2
			exit 1
		fi
	done
	shopt -u nullglob
}
apply_openwrt_patches "$FEED/build/patches-openwrt"
apply_openwrt_patches "$CUSTOM/patches-openwrt"

# 3. Config: builder common + upstream aw1000-feed + our deviations
log ".config"
configs=("$COMMON/config" "$COMMON/config.ppe-nss" "$FEED/build/config" "$CUSTOM/configs/extra.config")
cat "${configs[@]}" >.config
make defconfig

dropped=()
while IFS= read -r req; do
	grep -qxF "$req" .config || dropped+=("$req")
done < <(cat "${configs[@]}" |
	grep -E '^CONFIG_[A-Za-z0-9_-]+=' |
	awk -F= '{ last[$1] = $0 } END { for (s in last) print last[s] }' |
	grep -vE '=n$')
if ((${#dropped[@]})); then
	echo "defconfig dropped requested symbols:" >&2
	printf '  %s\n' "${dropped[@]}" >&2
	exit 1
fi

for sym in CONFIG_PACKAGE_uqmi CONFIG_PACKAGE_kmod-usb-net-qmi-wwan; do
	if grep -qE "^${sym}=[ym]" .config; then
		echo "$sym came back on; something depends on it:" >&2
		exit 1
	fi
done

for f in "${custom[@]}"; do
	sed -i "s/^CONFIG_FEED_${f}=.*/# CONFIG_FEED_${f} is not set/" .config
done

# 4. Overlay files: builder -> our files
log "overlay files"
rm -rf files
mkdir -p files
for src in "$COMMON/files" "$COMMON/files.ppe-nss"; do
	[[ -d "$src" ]] && cp -a "$src/." files/
done
find files -path '*ppe-update*' -prune -exec rm -rf {} +
if [[ -f files/etc/ssh/sshd_config ]]; then
	sed -i '/^#\?PermitEmptyPasswords/d' files/etc/ssh/sshd_config
	sed -i '/^PasswordAuthentication/a PermitEmptyPasswords yes' files/etc/ssh/sshd_config
	chmod 0600 files/etc/ssh/sshd_config
fi
if [[ -d "$CUSTOM/files" ]]; then
	cp -a "$CUSTOM/files/." files/
	find files -type d -exec chmod 0755 {} +
fi

[[ "$STEP" = prepare ]] && exit 0

log "download"
make download -j8

log "build"
make -j"$(nproc)" || make -j1 V=s

log "images"
ls -l bin/targets/qualcommax/ipq807x/*aw1000* 2>/dev/null

log "verify custom layer"
rootfs="$(echo staging_dir/target-*/root-qualcommax)"
for f in \
	usr/bin/aw1000ctl \
	etc/config/aw1000_custom \
	etc/uci-defaults/999-zz-aw1000-custom \
	usr/share/luci/menu.d/luci-app-aw1000-custom.json \
	usr/share/rpcd/acl.d/luci-app-aw1000-custom.json \
	www/luci-static/resources/view/aw1000-custom/overview.js \
	www/luci-static/resources/aw1000-custom/overview.css \
	www/luci-static/resources/aw1000-custom/logo.svg; do
	[ -f "$rootfs/$f" ] || { echo "missing from rootfs: $f" >&2; exit 1; }
done
[ -x "$rootfs/usr/bin/aw1000ctl" ] || { echo "aw1000ctl is not executable" >&2; exit 1; }

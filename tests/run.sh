#!/usr/bin/env bash
# Host-side checks for our firmware layer. No router and no build needed.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

sh -n feed/aw1000-custom/files/etc/uci-defaults/999-zz-aw1000-custom
python3 -m json.tool feed/aw1000-custom/files/usr/share/luci/menu.d/luci-app-aw1000-custom.json >/dev/null
python3 -m json.tool feed/aw1000-custom/files/usr/share/rpcd/acl.d/luci-app-aw1000-custom.json >/dev/null
if command -v node >/dev/null 2>&1; then
	node --check feed/aw1000-custom/files/www/luci-static/resources/view/aw1000-custom/overview.js
fi

if command -v ucode >/dev/null 2>&1; then
	UCODE=ucode python3 tests/test-aw1000ctl.py
else
	nix shell nixpkgs#ucode -c python3 tests/test-aw1000ctl.py
fi

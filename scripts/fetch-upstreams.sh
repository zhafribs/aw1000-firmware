#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAMS="$ROOT/.upstream"
LOCK="$ROOT/upstream.lock"

mkdir -p "$UPSTREAMS"

while IFS='|' read -r name url branch commit; do
	[[ -z "${name:-}" || "$name" == \#* ]] && continue
	dir="$UPSTREAMS/$name"
	if [[ ! -d "$dir/.git" ]]; then
		echo "==> fetching $name ($branch @ ${commit:0:12})"
		git init -q "$dir"
		git -C "$dir" remote add origin "$url"
	fi
	if ! git -C "$dir" cat-file -e "${commit}^{commit}" 2>/dev/null; then
		if ! git -C "$dir" fetch -q --depth 1 origin "$commit" 2>/dev/null; then
			git -C "$dir" fetch -q --depth 1 origin "$branch"
		fi
	fi
	git -C "$dir" checkout -q --detach "$commit"
	actual="$(git -C "$dir" rev-parse HEAD)"
	if [[ "$actual" != "$commit" ]]; then
		echo "ERROR: $name expected $commit, got $actual" >&2
		exit 1
	fi
	echo "ok  $name $branch ${commit:0:12}"
done < "$LOCK"

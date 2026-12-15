#!/usr/bin/env bash
# Pins the newest upstream releases of Herdr and herdr-core (Linux builds)
# into nix/sources.json, from releases.herdr.dev's own manifests. The sha256s
# are the ones upstream publishes.
#
#   ./update.sh               newest releases
#   ./update.sh 0.1.21 0.1.23 a given app version and core version
set -euo pipefail
cd "$(dirname "$0")"

releases=https://releases.herdr.dev

manifest() { # <app|core> [version]
  if [ -n "${2:-}" ]; then
    curl -fsSL "$releases/$1/$2/manifest.json"
  else
    curl -fsSL "$releases/$1/latest.json"
  fi
}

app=$(manifest app "${1:-}")
core=$(manifest core "${2:-}")

pick() { # manifest json -> {version, targets: linux-* only, url + sha256}
  jq '{version, targets: (.targets | with_entries(select(.key | startswith("linux-")) | .value |= {url, sha256}))}'
}

jq -n --argjson app "$(pick <<<"$app")" --argjson core "$(pick <<<"$core")" \
  '{"herdr-app": $app, "herdr-core": $core}' > nix/sources.json.new
mv nix/sources.json.new nix/sources.json

echo "herdr-app  $(jq -r '."herdr-app".version' nix/sources.json)  (needs core >= $(jq -r '.core_min // "?"' <<<"$app"))"
echo "herdr-core $(jq -r '."herdr-core".version' nix/sources.json)"

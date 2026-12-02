#!/usr/bin/env bash
# Build the Flutter web app and deploy it to the Vercel project lifafa-app.
# Usage: scripts/deploy-web.sh [--prod]   (default: preview)
# Fails if vercel.json is missing from the build, or if deep links do not return 200.
set -euo pipefail
U=/home/user
export XDG_DATA_HOME=$U/.local/share XDG_CONFIG_HOME=$U/.config
export PATH="$U/.local/node/bin:$U/.local/bin:$U/sdk/flutter/bin:$PATH"
cd "$(dirname "$0")/../app"

heavy-job --label "${TVC_TICKET:-TVCA-140}" -- flutter build web --release
[[ -f build/web/vercel.json ]] || { echo "FAIL: build/web/vercel.json missing (SPA rewrite would 404)" >&2; exit 1; }

cd build/web
vercel link --yes --project lifafa-app >/dev/null
rm -f .env.local
flags=(--yes); [[ "${1:-}" == "--prod" ]] && flags+=(--prod)
url=$(vercel deploy "${flags[@]}" | grep -oE 'https://[a-z0-9.-]+\.vercel\.app' | tail -1)
echo "deployed: $url"

# Deep links must return 200 (SPA rewrite). Deployment URLs may sit behind Vercel auth, so retry briefly.
n=$RANDOM  # fresh paths dodge edge-cached 404s from earlier deploys
for path in / /chk-$n /event/chk-$n/x; do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$url$path")
  echo "$path -> $code"
  [[ $code == 200 ]] || { echo "FAIL: $url$path returned $code" >&2; exit 1; }
done

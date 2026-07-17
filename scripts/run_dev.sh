#!/usr/bin/env bash
# Runs the app with config from .env, without baking keys into the repo.
#
#   cp .env.example .env && ./scripts/run_dev.sh
#
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ ! -f .env ]]; then
  echo "error: .env not found. Copy .env.example to .env first." >&2
  exit 1
fi

# shellcheck disable=SC1091
set -a; source .env; set +a

: "${STRIPE_PUBLISHABLE_KEY:?STRIPE_PUBLISHABLE_KEY is not set in .env}"
: "${API_BASE_URL:?API_BASE_URL is not set in .env}"

if [[ "${STRIPE_PUBLISHABLE_KEY}" == sk_* ]]; then
  echo "error: that is a SECRET key. Only pk_... belongs in the app." >&2
  exit 1
fi

exec flutter run \
  --dart-define=STRIPE_PUBLISHABLE_KEY="${STRIPE_PUBLISHABLE_KEY}" \
  --dart-define=API_BASE_URL="${API_BASE_URL}" \
  --dart-define=STRIPE_ENV="${STRIPE_ENV:-test}" \
  "$@"

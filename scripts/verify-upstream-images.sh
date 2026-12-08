#!/usr/bin/env bash
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
images_file="$(mktemp)"
trap 'rm -f "$images_file"' EXIT

find apps/casa platform/casa -type f -path '*/manifests/*' \( -name '*.yaml' -o -name '*.yml' \) -print0 |
  xargs -0 yq -r '.. | select(tag == "!!map" and has("image")) | .image | select(tag == "!!str")' |
  sort -u > "$images_file"

test -s "$images_file"
verified=0
skipped=0
while IFS= read -r image; do
  identity=''
  case "$image" in
    ghcr.io/cloudnative-pg/postgresql|ghcr.io/cloudnative-pg/postgresql:*|ghcr.io/cloudnative-pg/postgresql@*)
      identity='^https://github\.com/cloudnative-pg/postgres-containers/' ;;
    grafana/tempo|grafana/tempo:*|grafana/tempo@*|docker.io/grafana/tempo|docker.io/grafana/tempo:*|docker.io/grafana/tempo@*)
      identity='^https://github\.com/grafana/tempo/\.github/workflows/sign-and-attest\.yml@' ;;
    renovate/renovate|renovate/renovate:*|renovate/renovate@*|docker.io/renovate/renovate|docker.io/renovate/renovate:*|docker.io/renovate/renovate@*)
      identity='^https://github\.com/renovatebot/renovate/\.github/workflows/.+' ;;
    otel/opentelemetry-collector-contrib|otel/opentelemetry-collector-contrib:*|otel/opentelemetry-collector-contrib@*|docker.io/otel/opentelemetry-collector-contrib|docker.io/otel/opentelemetry-collector-contrib:*|docker.io/otel/opentelemetry-collector-contrib@*)
      identity='^https://github\.com/open-telemetry/opentelemetry-collector-releases/\.github/workflows/base-release\.yaml@refs/tags/[^/]+$' ;;
    *)
      printf 'Not verified: %s\n' "$image"
      skipped=$((skipped + 1))
      continue ;;
  esac
  if [[ ! "$image" =~ ^[^[:space:]@]+@sha256:[a-f0-9]{64}$ ]]; then
    printf 'Image must have a sha256 digest: %s\n' "$image" >&2
    exit 1
  fi
  printf 'Verifying: %s\n' "$image"
  cosign verify --certificate-identity-regexp "$identity" \
    --certificate-oidc-issuer 'https://token.actions.githubusercontent.com' "$image" > /dev/null
  verified=$((verified + 1))
done < "$images_file"
printf 'Verified: %s; not verified: %s\n' "$verified" "$skipped"
test "$verified" -gt 0

#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "usage: $0 <module> <terraform-command> [args...]" >&2
  exit 2
fi

module="$1"
shift

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$script_dir/.." && pwd)"

case "$module" in
  tailscale)
    dir="$root/infra/global/terraform/tailscale"
    ;;
  *)
    dir="$root/infra/casa/terraform/$module"
    ;;
esac

if [ ! -f "$dir/main.tf" ]; then
  echo "unknown module: $module" >&2
  exit 2
fi

export VAULT_ADDR="${VAULT_ADDR:-https://vault.biplane.casa}"

vault_field() {
  local path="$1"
  local field="$2"
  local value

  value="$(vault kv get -field="$field" "$path")"
  if [ -z "$value" ]; then
    echo "empty credential: $path ($field)" >&2
    exit 1
  fi
  printf '%s' "$value"
}

put_env() {
  local name="$1"
  local path="$2"
  local field="$3"
  local value

  value="$(vault_field "$path" "$field")"
  export "$name=$value"
}

put_env AWS_ACCESS_KEY_ID kv/rustfs/credentials RUSTFS_ACCESS_KEY
put_env AWS_SECRET_ACCESS_KEY kv/rustfs/credentials RUSTFS_SECRET_KEY

case "$module" in
  forgejo)
    put_env FORGEJO_API_TOKEN kv/forgejo/@terraform/token FORGEJO_API_TOKEN
    ;;
  technitium)
    put_env TECHNITIUM_API_TOKEN kv/technitium/@terraform/api-token TECHNITIUM_API_TOKEN
    ;;
  uptime-kuma)
    put_env UPTIMEKUMA_USERNAME kv/uptime-kuma/@terraform/sync UPTIME_KUMA_USERNAME
    put_env UPTIMEKUMA_PASSWORD kv/uptime-kuma/@terraform/sync UPTIME_KUMA_PASSWORD
    ;;
  tailscale)
    put_env TAILSCALE_API_KEY kv/tailscale/api-key TAILSCALE_API_KEY
    ;;
  stalwart)
    export STALWART_USER=admin
    put_env STALWART_PASSWORD kv/mailserver/admin STALWART_ADMIN_PASS
    ;;
esac

exec terraform -chdir="$dir" "$@"

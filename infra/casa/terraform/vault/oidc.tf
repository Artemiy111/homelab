ephemeral "vault_kv_secret_v2" "oidc" {
  mount = "kv"
  name  = "vault/oidc"
}

resource "vault_jwt_auth_backend" "oidc" {
  path               = "oidc"
  type               = "oidc"
  description        = "OIDC login via Zitadel"
  oidc_discovery_url = "https://id.${local.domain}"
  bound_issuer       = "https://id.${local.domain}"
  default_role       = "terraform"

  oidc_client_id_wo             = ephemeral.vault_kv_secret_v2.oidc.data["OIDC_CLIENT_ID"]
  oidc_client_id_wo_version     = 1
  oidc_client_secret_wo         = ephemeral.vault_kv_secret_v2.oidc.data["OIDC_CLIENT_SECRET"]
  oidc_client_secret_wo_version = 1

  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_jwt_auth_backend_role" "terraform" {
  backend      = vault_jwt_auth_backend.oidc.path
  role_name    = "terraform"
  role_type    = "oidc"
  user_claim   = "sub"
  bound_claims = { vault_policy = "terraform" }

  oidc_scopes = ["openid", "profile", "email"]
  allowed_redirect_uris = [
    "https://vault.${local.domain}/ui/vault/auth/oidc/oidc/callback",
    "http://localhost:8250/oidc/callback",
  ]

  token_policies = ["terraform"]
  token_ttl      = 3600
  token_max_ttl  = 86400
}

resource "vault_jwt_auth_backend_role" "admin" {
  backend      = vault_jwt_auth_backend.oidc.path
  role_name    = "admin"
  role_type    = "oidc"
  user_claim   = "sub"
  bound_claims = { role = "admin" }

  oidc_scopes = ["openid", "profile", "email"]
  allowed_redirect_uris = [
    "https://vault.${local.domain}/ui/vault/auth/oidc/oidc/callback",
    "http://localhost:8250/oidc/callback",
  ]

  token_policies = ["admin"]
  token_ttl      = 1800
  token_max_ttl  = 7200
}

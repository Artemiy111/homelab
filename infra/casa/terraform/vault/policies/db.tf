# Политики приложений, у которых есть базовый пароль БД. Он вынесен в отдельный
# путь `db`, потому что то же значение читает CNPG из своего неймспейса
# (правило 2 ADR 0006), и его ротация не должна затрагивать остальное.

resource "vault_policy" "app_authentik" {
  name = "app/authentik"

  policy = <<-EOT
    path "kv/data/authentik/db"           { capabilities = ["read"] }
    path "kv/metadata/authentik/db"       { capabilities = ["read", "list"] }
    path "kv/data/authentik/secrets"      { capabilities = ["read"] }
    path "kv/metadata/authentik/secrets"  { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_glitchtip" {
  name = "app/glitchtip"

  policy = <<-EOT
    path "kv/data/glitchtip/db"           { capabilities = ["read"] }
    path "kv/metadata/glitchtip/db"       { capabilities = ["read", "list"] }
    path "kv/data/glitchtip/secrets"      { capabilities = ["read"] }
    path "kv/metadata/glitchtip/secrets"  { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_immich" {
  name = "app/immich"

  policy = <<-EOT
    path "kv/data/immich/db"      { capabilities = ["read"] }
    path "kv/metadata/immich/db"  { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_linkwarden" {
  name = "app/linkwarden"

  policy = <<-EOT
    path "kv/data/linkwarden/db"           { capabilities = ["read"] }
    path "kv/metadata/linkwarden/db"       { capabilities = ["read", "list"] }
    path "kv/data/linkwarden/secrets"      { capabilities = ["read"] }
    path "kv/metadata/linkwarden/secrets"  { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_openartifact" {
  name = "app/openartifact"

  policy = <<-EOT
    path "kv/data/openartifact/db"             { capabilities = ["read"] }
    path "kv/metadata/openartifact/db"         { capabilities = ["read", "list"] }
    path "kv/data/openartifact/secrets"        { capabilities = ["read"] }
    path "kv/metadata/openartifact/secrets"    { capabilities = ["read", "list"] }
    path "kv/data/openartifact/bootstrap"      { capabilities = ["read"] }
    path "kv/metadata/openartifact/bootstrap"  { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_open_webui" {
  name = "app/open-webui"

  policy = <<-EOT
    path "kv/data/open-webui/db"           { capabilities = ["read"] }
    path "kv/metadata/open-webui/db"       { capabilities = ["read", "list"] }
    path "kv/data/open-webui/secrets"      { capabilities = ["read"] }
    path "kv/metadata/open-webui/secrets"  { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_paperless" {
  name = "app/paperless"

  policy = <<-EOT
    path "kv/data/paperless/db"           { capabilities = ["read"] }
    path "kv/metadata/paperless/db"       { capabilities = ["read", "list"] }
    path "kv/data/paperless/secrets"      { capabilities = ["read"] }
    path "kv/metadata/paperless/secrets"  { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_postgres" {
  name = "app/postgres"

  policy = <<-EOT
    path "kv/data/postgres/playground"      { capabilities = ["read"] }
    path "kv/metadata/postgres/playground"  { capabilities = ["read", "list"] }
    path "kv/data/postgres/pgweb"           { capabilities = ["read"] }
    path "kv/metadata/postgres/pgweb"       { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_mas" {
  name = "app/mas"

  policy = <<-EOT
    path "kv/data/mas/db"           { capabilities = ["read"] }
    path "kv/metadata/mas/db"       { capabilities = ["read", "list"] }
    path "kv/data/mas/secrets"      { capabilities = ["read"] }
    path "kv/metadata/mas/secrets"  { capabilities = ["read", "list"] }
    path "kv/data/mas/oidc"         { capabilities = ["read"] }
    path "kv/metadata/mas/oidc"     { capabilities = ["read", "list"] }
  EOT
}

resource "vault_policy" "app_zitadel" {
  name = "app/zitadel"

  policy = <<-EOT
    path "kv/data/zitadel/db"                     { capabilities = ["read"] }
    path "kv/metadata/zitadel/db"                 { capabilities = ["read", "list"] }
    path "kv/data/zitadel/admin"                  { capabilities = ["read"] }
    path "kv/metadata/zitadel/admin"              { capabilities = ["read", "list"] }
    path "kv/data/zitadel/masterkey"              { capabilities = ["read"] }
    path "kv/metadata/zitadel/masterkey"          { capabilities = ["read", "list"] }
    path "kv/data/zitadel/login-service-key"      { capabilities = ["read"] }
    path "kv/metadata/zitadel/login-service-key"  { capabilities = ["read", "list"] }
    path "kv/data/zitadel/session-cookie"         { capabilities = ["read"] }
    path "kv/metadata/zitadel/session-cookie"     { capabilities = ["read", "list"] }
  EOT
}

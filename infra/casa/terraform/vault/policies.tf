resource "vault_policy" "terraform" {
  name = "terraform"

  policy = <<-EOT
    path "auth/token/create" {
      capabilities = ["update"]
    }

    path "auth/token/lookup-self" {
      capabilities = ["read"]
    }

    path "sys/capabilities-self" {
      capabilities = ["update"]
    }

    path "sys/policies/acl" {
      capabilities = ["list"]
    }

    path "sys/policies/acl/*" {
      capabilities = ["create", "read", "update", "delete"]
    }

    path "auth/kubernetes/config" {
      capabilities = ["create", "read", "update", "delete"]
    }

    path "auth/kubernetes/role/*" {
      capabilities = ["create", "read", "update", "delete", "list"]
    }

    path "kv/data/rustfs/credentials" {
      capabilities = ["read"]
    }

    path "kv/metadata/rustfs/credentials" {
      capabilities = ["read", "list"]
    }

    path "kv/data/technitium/@terraform/api-token" {
      capabilities = ["read"]
    }

    path "kv/metadata/technitium/@terraform/api-token" {
      capabilities = ["read", "list"]
    }

    path "kv/data/forgejo/@terraform/token" {
      capabilities = ["read"]
    }

    path "kv/metadata/forgejo/@terraform/token" {
      capabilities = ["read", "list"]
    }

    path "kv/data/mailserver/@terraform/api-token" {
      capabilities = ["read"]
    }

    path "kv/metadata/mailserver/@terraform/api-token" {
      capabilities = ["read", "list"]
    }

    path "kv/data/uptime-kuma/@terraform/sync" {
      capabilities = ["read"]
    }

    path "kv/metadata/uptime-kuma/@terraform/sync" {
      capabilities = ["read", "list"]
    }

    path "kv/data/tailscale/api-key" {
      capabilities = ["read"]
    }

    path "kv/metadata/tailscale/api-key" {
      capabilities = ["read", "list"]
    }

    path "kv/data/mailserver/admin" {
      capabilities = ["read"]
    }

    path "kv/metadata/mailserver/admin" {
      capabilities = ["read", "list"]
    }

    path "sys/auth" {
      capabilities = ["read", "list"]
    }

    path "sys/auth/oidc" {
      capabilities = ["create", "read", "update", "delete", "sudo"]
    }

    path "sys/auth/oidc/tune" {
      capabilities = ["read", "update", "sudo"]
    }

    path "sys/mounts/auth/oidc" {
      capabilities = ["create", "read", "update", "delete", "sudo"]
    }

    path "sys/mounts/auth/oidc/tune" {
      capabilities = ["read", "update", "sudo"]
    }

    path "auth/oidc/config" {
      capabilities = ["create", "read", "update", "delete"]
    }

    path "auth/oidc/role/*" {
      capabilities = ["create", "read", "update", "delete", "list"]
    }

    path "kv/data/vault/oidc" {
      capabilities = ["read"]
    }

    path "kv/metadata/vault/oidc" {
      capabilities = ["read", "list"]
    }
  EOT
}

resource "vault_policy" "admin" {
  name = "admin"

  policy = <<-EOT
    path "auth/*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }

    path "database/*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }

    path "identity/*" {
      capabilities = ["create", "read", "update", "delete", "list"]
    }

    path "kv/*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }

    path "pki/*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }

    path "ssh/*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }

    path "sys/audit*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }

    path "sys/auth*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }

    path "sys/capabilities*" {
      capabilities = ["update"]
    }

    path "sys/config*" {
      capabilities = ["create", "read", "update", "delete", "list"]
    }

    path "sys/health" {
      capabilities = ["read"]
    }

    path "sys/internal/ui/mounts*" {
      capabilities = ["read"]
    }

    path "sys/leases*" {
      capabilities = ["create", "read", "update", "delete", "list"]
    }

    path "sys/mounts*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }

    path "sys/plugins*" {
      capabilities = ["read", "list"]
    }

    path "sys/policies/acl*" {
      capabilities = ["create", "read", "update", "delete", "list"]
    }

    path "sys/seal-status" {
      capabilities = ["read"]
    }

    path "sys/tools*" {
      capabilities = ["create", "update"]
    }

    path "sys/wrapping*" {
      capabilities = ["create", "read", "update", "delete", "list"]
    }

    path "transit/*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }
  EOT
}


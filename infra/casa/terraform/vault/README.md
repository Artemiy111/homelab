# Vault (Terraform)

Политики, роли и методы аутентификации `kubernetes` и `oidc` в HashiCorp Vault.
Сам сервер — `apps/casa/vault/`; здесь только доступы: какое приложение что читает
и кто может войти.

## Что управляется

| Файл | Что описывает |
| --- | --- |
| `k8s.tf` | метод `auth/kubernetes` — Vault проверяет токен ServiceAccount через API кластера |
| `roles.tf` | роль на приложение: ServiceAccount `vso-<app>` в своём namespace и политика `app/<app>` |
| `policies.tf` | политика `terraform` — то, чем запускается сам модуль, и чтение кредов провайдеров из `kv/.../@terraform/...`; политика `admin` — ограниченное управление Vault |
| `policies-db.tf` | политики `db/<app>` для CNPG: те же пути, что у приложения, но отдельным токеном оператора |
| `policies/` | политики приложений `app/<app>` |
| `oidc.tf` | метод `auth/oidc` через Zitadel и роли `terraform` (claim `vault_policy`) и `admin` (claim `role`) |

## Запуск

На macOS — войти через Zitadel и запустить Terraform:

```sh macOS
vault login -address="https://vault.<домен>" -method=oidc role=terraform

cd infra/casa/terraform/vault
terraform init
terraform plan
```

Если OIDC недоступен, токен политики `terraform` живёт 24 часа и выпускается
из кластера с правами администратора:

```sh
vault token create -policy=terraform -period=24h -orphan -display-name=terraform-macos
```

Для state и `rustfs` нужны `AWS_ACCESS_KEY_ID` и `AWS_SECRET_ACCESS_KEY` из
`kv/rustfs/credentials`; адрес Vault объявлен в `locals.tf`, токен берётся из
`~/.vault-token`.

## OIDC-вход через Zitadel

Приложение `Vault` и роль проекта `terraform` создаются в
`infra/casa/terraform/zitadel/`; action `addRole` на триггере
`PRE_USERINFO_CREATION` в потоке `CUSTOMISE_TOKEN` выставляет claim
`vault_policy = "terraform"` пользователям с этой ролью. В Vault роль `terraform`
пускает только токены с таким claim и выдаёт политику `terraform` на 1 час (до
24 часов).

Тот же action выставляет claim `role = "admin"` пользователям с проектной ролью
`admin`, а роль Vault `admin` привязана к нему и выдаёт политику `admin` на 30
минут (до 2 часов). Политика разрешает управление KV, auth-методами и ролями,
политиками, identity, audit, leases, mounts и OIDC, но не даёт root-only
операций вроде `sys/seal`, `sys/raw`, `sys/rekey` и `sys/generate-root`. Вход:

```sh
vault login -method=oidc role=admin
```

В UI при входе через OIDC нужно выбрать роль `admin`. Любой пользователь с
проектной ролью `admin` в Zitadel получает эту возможность.

Client ID и secret приложения `Vault` лежат в Vault по пути `kv/vault/oidc`
(ключи `OIDC_CLIENT_ID`, `OIDC_CLIENT_SECRET`). Модуль читает их ephemeral-
ресурсом и передаёт в write-only атрибуты `oidc_client_id_wo` и
`oidc_client_secret_wo`, поэтому в Terraform state они не попадают. При ротации
секрета в Zitadel обновить `kv/vault/oidc` и увеличить
`oidc_client_secret_wo_version` в `oidc.tf`; при смене client ID — также
`oidc_client_id_wo_version`. После этого — `terraform plan` и `apply`.

## Новый секрет приложения

1. Завести значение в Vault по пути `kv/<сервис>/<секрет>`
   (`docs/adr/0006-vault-secret-path-layout.md`).
2. Добавить в политику `app/<сервис>` два пути: `kv/data/…` и
   `kv/metadata/…`.
3. `terraform plan` — в выводе только добавленные пути.
4. `terraform apply`.
5. Проверить, что `VaultStaticSecret` юнита перешёл в `True`: без права VSO
   получает `permission denied` и Secret не создаёт.

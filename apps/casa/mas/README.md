# Matrix Authentication Service

MAS — OAuth 2.0/OpenID Provider для Matrix (MSC3861). Нужен из-за Element X: он
не умеет легаси-SSO, единственный непарольный вход — OAuth. Synapse переведён на
делегирование и сам сессий не выдаёт.

## Устройство

MAS — источник истины по учёткам и токенам; Synapse проверяет токены
интроспекцией (`matrix_authentication_service` в конфиге). Люди приходят из
Zitadel: приложение `Matrix Authentication Service` с redirect
`https://mas.<домен>/upstream/callback/<ulid>`, тот же `<ulid>` — `id` провайдера.
`synapse_idp_id: oidc-zitadel` нужен `syn2mas` при миграции.

Листенеров два: `web` (discovery, human, oauth, compat, assets, adminapi) наружу
через Envoy Gateway, `internal` — только `/health` для проб.

`adminapi` в публичном листенере нужен Element Admin: браузер ходит в
`/api/admin/v1`. Ресурс ничего не открывает: доступ по скоупу `urn:mas:admin`,
который выдаётся только `can_request_admin`.

## Секреты

| Путь Vault | Ключи |
|---|---|
| `kv/mas/oidc` | `client_secret` |
| `kv/mas/secrets` | `matrix_secret`, `encryption`, ключи подписи |
| `kv/mas/db` | пароль роли Postgres |

`client_id` Zitadel — не секрет и лежит в `config.yaml`.

## Ограничения

- Одна реплика: `mas-cli server` держит HTTP и воркер. Масштабирование требует
  `--no-worker` и `mas-cli worker`.
- `passwords.enabled: false`: вход только через Zitadel.
- Признак админа — `can_request_admin` в MAS; флаг `admin` в Synapse после
  делегирования прав не даёт.

Проверка и обслуживание — в `RUNBOOK.md`.

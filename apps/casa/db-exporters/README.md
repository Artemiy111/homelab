# DB exporters

Prometheus-экспортеры для баз, которые ещё не в CloudNativePG: один под на
инстанс, в namespace своего сервиса. vmagent собирает метрики через
`VMServiceScrape` и пишет в VictoriaMetrics.

Базы CNPG сюда не входят: instance-manager отдаёт `/metrics` на порту `metrics`
(9187), vmagent находит их через job `cnpg`. Отдельных подов нет для `immich`,
`dawarich`, `zitadel`, `paperless`, `glitchtip`, `playground`, `authentik`,
`forgejo`, `sure`, `nextcloud`, `element` — их метрики приходят из `immich-db`,
`dawarich-db`, `zitadel-db` и `shared` (базы различаются по `datname`).

## Почему по поду на базу

Не трогает поды баз, не использует beta multi-target и берёт креды из того же
Secret, что и база. Альтернативы:

- **multi-target** — меньше подов, но у `postgres_exporter` это BETA и все
  пароли в одном конфиге;
- **sidecar** — production-паттерн, но правит все Deployment'ы баз и их Service.

## Что покрыто

Redis/Valkey: `dawarich-redis`, `element-valkey`, `glitchtip-valkey`,
`immich-valkey`, `nextcloud-redis`, `paperless-broker`, `sure-redis` — без
аутентификации, нужен только `REDIS_ADDR`.

MariaDB: `uptime-kuma-mariadb-exporter` → `uptime-kuma-mariadb:3306`, пользователь
`root`, пароль из Secret `uptime-kuma-mariadb-root`
(`INIT_UPTIME_KUMA_MARIADB_ROOT_PASSWORD`).

Эксплуатация — в `RUNBOOK.md`.

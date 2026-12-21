# HashiCorp Vault — сервер и синхронизация секретов

Секреты доставляет Vault через VSO — единственный путь в кластере. Политики,
роли и метод `kubernetes` управляются terraform
(`infra/casa/terraform/vault/README.md`).

Пока значение в Vault не заведено, `VaultStaticSecret` не в статусе `synced` —
это ожидаемо.

## Важно

- **Auto-unseal не настроен:** после рестарта Vault снова `sealed`, и ни один
  `VaultStaticSecret` не синхронизируется. На KMS в k0s вариантов нет (ADR 0005).
- Unseal-ключи и root token хранить **отдельно** от сервера, вне репозитория.
- Внутри кластера `8200` без TLS, HTTPS снаружи даёт Envoy Gateway:
  `VAULT_ADDR` внутри `http://`, снаружи `https://`.
- Хранилище — raft на Longhorn (`longhorn-retain`). Удаление PVC не стирает том
  молча: PV уходит в `Released`, том остаётся в `volumes.longhorn.io`.
- `/v1/sys/metrics` отдаётся без токена (`telemetry` в `listener`); в дефолте
  чарта блок закомментирован, и vmagent получает 401.

## Алёрты

`VMRule` в `platform/casa/vault/manifests/vmrules.yaml` — критичный алерт
`Vault sealed` (`source="vmalert"`). Он срабатывает и когда Vault запечатан
(`vault_core_unsealed == 0`), и когда метрики нет (`absent(vault_core_unsealed)`).

Vault 2.0.4 не отдаёт `vault_core_sealed`: есть только `vault_core_unsealed`
(`1` у открытого, `0` после seal). `/v1/sys/metrics` при sealed продолжает
отвечать `200`, но цикл обновления метрик останавливается, и gauge исчезает по
истечении `prometheus_retention_time`; остальные метрики остаются. Поэтому
`absent()` обязателен в условии: без него алерт погас бы после истечения gauge.
`up{job="vault"} == 0` — про недоступность Vault или скрейпа, а не про sealed.

Пока Vault sealed, не синхронизируются `VaultStaticSecret`: ротация не доходит до
кластера, а удалённый Secret не восстановится. Реакция — в `RUNBOOK.md`.

Эксплуатация — в `RUNBOOK.md`.

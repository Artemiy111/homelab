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

Эксплуатация — в `RUNBOOK.md`.

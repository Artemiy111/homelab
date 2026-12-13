# sure

Self-hosted учёт личных финансов. URL: `https://sure.example.com/`.

- `web` (Rails) — HTTP;
- `worker` (Sidekiq) — фоновые задачи.

Оба пишут вложения в один том.

## Хранилище

- база — PostgreSQL общего кластера CNPG `shared`; роль и база `sure`;
- пароль — `kv/sure/db`, два Secret'а: `sure/sure-db-auth` (под) и
  `databases/sure-db-auth` (CNPG);
- вложения — PVC `sure-storage` на Longhorn, общий для `web` и `worker`;
- Redis — брокер Sidekiq (PVC `sure-redis`, потеря очереди допустима).

Почта, аналитика и внешние AI-ключи не настроены: LLM ходит в локальный
`local-ai` без ключа.

# GlitchTip

Сбор ошибок приложений, совместимый с Sentry SDK.
URL: `https://glitchtip.example.com/`.

## Хранилище

- PostgreSQL общего кластера CNPG `shared` — учётки, проекты, события;
- отдельный том — source maps и DIF;
- Valkey — очередь, кэш и сессии.

Миграции создают схему, но не восстанавливают данные. Для полного восстановления
нужны и база, и том артефактов.

## Процесс

С версии 7 это один процесс: granian обслуживает HTTP, там же очередь и
планировщик. Отдельного worker'а нет, `SERVER_ROLE` отвергается. Масштабирование —
реплики того же пода, а не роли. Схему накатывает init-контейнер, процесс
стартует с `SKIP_INIT`.

Лимит памяти — единственный предохранитель, пик даёт пачка событий. Под один:
том артефактов `ReadWriteOnce`, миграции не должны идти параллельно.

## Артефакты

Source maps и DIF лежат на отдельном томе: web принимает чанки и собирает файл.
При нескольких репликах сборка может попасть в под без чанков и упасть с
`FileNotFoundError` — тогда нужен RWX или S3. Потеря тома стоит только повторной
загрузки карт.

## Вход через Zitadel

Задать OIDC-приложение env нельзя: есть только URL'ы отдельных провайдеров.
Штатный путь — `SocialApp` в Django admin; per-org SSO в v6 рассчитан на уже
существующую организацию.

Поэтому init-контейнер web на каждом старте выполняет
`bootstrap.configmap.yaml`: upsert `SocialApp` с `provider_id` `zitadel` из
`GLITCHTIP_CLIENT_ID` и `GLITCHTIP_CLIENT_SECRET` (Vault). Пустые переменные —
шаг пропускается. `provider_id` входит в callback URL.

Остальное:

- `ENABLE_SOCIAL_APPS_USER_REGISTRATION=true` — вход создаёт пользователя;
- `SOCIAL_AUTH_BLOCK_PRIVATE_IPS=false` — разрешает discovery к IdP в LAN;
- администратором вход не делает: права выдаются после первого входа;
- `ENABLE_ORGANIZATION_CREATION=true` — организацию заводит любой вошедший.

## Source maps

Карты заливает `sentry-cli` в Job юнита `petri-nets`. GlitchTip сообщает
абсолютный адрес из `GLITCHTIP_URL`, а из кластера он упирается в NetworkPolicy,
поэтому включён `GLITCHTIP_CHUNK_UPLOAD_USE_RELATIVE_URL`.

Токен — `kv/glitchtip/@petri-nets/sourcemaps-token`. Нужны scope `project:write`
и `project:releases`.

Первый вход и проверка — в `RUNBOOK.md`.

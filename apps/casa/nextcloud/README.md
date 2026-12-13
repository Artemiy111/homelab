# Nextcloud

Файловое облако доступно только в локальной сети и через Tailscale по адресу
`https://nextcloud.example.com/`. Envoy Gateway завершает TLS; порты Nextcloud,
PostgreSQL и Redis на хост не публикуются.

## База

PostgreSQL в общем кластере CNPG `shared` (namespace `databases`). Роль
`nextcloud`, база и NetworkPolicy объявлены в `platform/casa/cnpg/`; пароль
приходит из Vault (`kv/nextcloud/db`) в два Secret'а: `nextcloud-db-auth` для
роли и `nextcloud-db` для приложения.

Реальные параметры подключения живут в `config.php` внутри тома `html`, а не в
env: переменная `POSTGRES_HOST` учитывается только при первой установке. Хост,
пользователь и пароль БД меняются через
`occ config:system:set dbhost/dbuser/dbpassword`.

## Фоновые задания

Контейнер `cron` запускает `cron.php` каждые пять минут. После первого запуска
режим фоновых заданий переключается на `Cron`. Тяжёлые ежедневные задания идут в
00:00 UTC, `default_phone_region` — `RU`.

SMTP намеренно не задаётся в конфигурации: его настраивают в административном
интерфейсе после выбора провайдера.

## Резервное копирование

Не настроено, проверенной процедуры восстановления нет.

Первый запуск, проверка и обновление — в `RUNBOOK.md`.

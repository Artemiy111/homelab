# Mailserver (Stalwart + Bulwark)

Stalwart — MTА, SMTP, IMAP и JMAP в одном контейнере. Bulwark — JMAP-клиент
поверх него.

| Что | Порт |
|---|---|
| SMTP приём | `25` |
| SMTP implicit TLS | `465` |
| IMAP | `993` |
| JMAP / API Stalwart | `80` (в контейнере 8080), наружу `https://mailserver.example.com/` |
| Веб-почта Bulwark | `https://mail.example.com/` |

Секреты — `kv/mailserver/secret`: `DOMAIN` и `STALWART_ADMIN_PASS`.

## Хранение

Три каталога: конфигурация Stalwart (`/etc/stalwart`), база Stalwart (каталоги,
почта) и данные Bulwark.

`JMAP_SERVER_URL` — публичный `https://mailserver.<домен>`, а не внутренний
`http://mailserver.mailserver.svc.cluster.local`: Bulwark v1.8 ищет JMAP-сессию из
браузера, и внутренний хостнейм там недоступен. Публичный адрес проходит CSP
(`connect-src 'self' https:`).

## DNS и сертификаты

HTTPS для `mailserver.*` и `mail.*` — wildcard cert-manager на Envoy Gateway.
Записи `A`/`AAAA` должны указывать на сервер.

Порт `25` требует, чтобы провайдер не блокировал входящий SMTP. `465` —
альтернативная точка приёма.

Управление и первый вход — в `RUNBOOK.md`.

## Конфигурация

План `manifests/config/plan.ndjson` задаёт домен, имя сервера, сертификат и
телеметрию. Argo CD применяет его после синхронизации через Stalwart CLI.
Почтовые ящики и другие настройки остаются в базе Stalwart. Значения секретов
в плане не хранятся; задачи используют учётную запись восстановления из Vault.

Argo CD не видит изменения настроек непосредственно в базе и не исправляет их
до следующей полной синхронизации.

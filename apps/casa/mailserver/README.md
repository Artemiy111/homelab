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

Браузер обращается к JMAP на другом origin, поэтому в Stalwart включён
permissive CORS (`stalwart_http.mail` в Terraform-модуле). Без него Bulwark
показывает «does not allow sign-ins from this website», а запросы к `/jmap`
падают с `CORS Missing Allow Origin`.

## DNS и сертификаты

HTTPS для `mailserver.*` и `mail.*` — wildcard cert-manager на Envoy Gateway.
Записи `A`/`AAAA` должны указывать на сервер.

Порт `25` требует, чтобы провайдер не блокировал входящий SMTP. `465` —
альтернативная точка приёма.

Управление и первый вход — в `RUNBOOK.md`.

## Конфигурация

Домен, имя сервера, сертификат, метрики и OTLP-трассировщик Stalwart описаны в
Terraform-модуле `infra/casa/terraform/stalwart/`. Его применяют с macOS через
`terraform plan`/`apply`; Argo CD эту часть не доставляет. Почтовые ящики и
остальные настройки остаются в базе Stalwart. Пароли и приватный ключ в
конфигурации модуля не хранятся: он ссылается на файлы в контейнере, а учётные
данные администратора берёт из окружения.

# Mailserver (Stalwart + Bulwark)

Почтовый сервер [Stalwart](https://stalwarthq.com) с веб-почтой
[Bulwark](https://github.com/bulwarkmail). Stalwart совмещает MTА, SMTP, IMAP
и JMAP в одном контейнере; Bulwark — лёгкий JMAP-клиент поверх него.

- SMTP: `25` (приём), `465` (implicit TLS)
- IMAP: `993`
- JMAP / API Stalwart: порт `80` (Service; в контейнере слушает 8080), за Envoy Gateway на
  `https://mailserver.example.com/`
- Веб-почта Bulwark: `https://mail.example.com/`

Секреты сервиса приходят из Vault (`kv/mailserver/secret`): домен подставляется
из `DOMAIN`, случайный пароль администратора — в `STALWART_ADMIN_PASS`.

## Хранение данных

`JMAP_SERVER_URL` указывает на публичный HTTPS-адрес
админки Stalwart (`https://mailserver.<домен>`), а не на внутренний
`http://mailserver.mailserver.svc.cluster.local`: Bulwark v1.8 выполняет
обнаружение JMAP-сессии из браузера, и внутренний хостнейм там недоступен.
Публичный адрес обходит и CSP (`connect-src 'self' https:`), и недоступность
`mailserver` вне внутренней сети.

Персистентные данные сервиса разделены на три каталога: конфигурация Stalwart
(монтируется в `/etc/stalwart`), база Stalwart (каталоги, почта) и данные
Bulwark.

## DNS и сертификаты

HTTPS для `mailserver.*` и `mail.*` использует wildcard-сертификат
cert-manager на шлюзе Envoy. Записи `A`/`AAAA` на эти имена должны указывать на сервер.

Обратите внимание: публикация порта `25` на роутере требует, чтобы провайдер не
блокировал входящий SMTP. Порт `465` — альтернативная точка приёма для
клиентов.

Управление и первый вход — в `RUNBOOK.md`.

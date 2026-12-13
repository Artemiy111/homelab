# Gatus

Основной декларативный монитор доступности. URL: `https://uptime.example.com/`.

История проверок — PostgreSQL в общем кластере CNPG `shared`; роль, база и
NetworkPolicy объявлены в `platform/casa/cnpg/`. Пароль приходит в Secret
`gatus-db` (`GATUS_DB_PASSWORD`) и подставляется в `storage.path`. Процедура
бэкапа общего кластера не подтверждена; история с SQLite не переносилась.

## Каналы

| Канал | Как | Секрет |
|---|---|---|
| ntfy | публичный топик, исходящий HTTP | тема из `kv/ntfy/topic` |
| Telegram | бот в группу или личку | `kv/gatus/@telegram/telegram-notification`: `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` |
| 3x-ui egress | forward proxy для Telegram и проверки egress | `kv/3x-ui/@gatus/egress` |

Чтобы не слать уведомления на время обслуживания, поднимите
`failure-threshold` или остановите проверки.

**Токен Telegram виден в логах пода:** Gatus печатает URL с токеном, Alloy
вырезает его перед Loki, но `kubectl logs` отдаёт как есть. Засветившийся токен
меняется через `/revoke`, новое значение — в Vault, затем перезапуск Gatus.
ID супергруппы отрицательный (`-100…`); в BotFather отключите privacy mode.

Пароль прокси попадает в URL: в Vault он без `@`, `:`, `/`, `#`, `%` и
пробелов. Проверка «Xray proxy egress» идёт через тот же прокси и станет DOWN,
если реквизиты сломаны.

## Проверки

| Группа | Что проверяет |
|---|---|
| Zitadel | OIDC discovery с точным `issuer`; страница входа после редиректа |
| External | DNS через CoreDNS, DNS через Technitium, HTTPS-эндпоинт |
| External: Actions | `data.forgejo.org`, git-эндпоинт `actions/checkout` |
| External: GitHub | `github.com/robots.txt` |
| External: GHCR, Docker Hub | `/v2/`; `401` без токена означает, что реестр жив |
| External: Google, Yandex | референсы общего доступа в интернет |

`/debug/healthz` не используется: он отвечает `200`, пока жив процесс, и не
говорит, что discovery и вход обслуживаются. Проверки разделены, чтобы отказ
одного пода `zitadel-login` не выглядел как отказ всего IdP.

Группа `External` отвечает на вопрос «сломалось у нас или у сервиса». Если DNS
через CoreDNS падает, а через Technitium зелёный — виноват промежуточный
резолвер. `interval: 15s` выбран по длительности реальных отказов: при `60s` и
пороге `3` окна до трёх минут проходят незамеченными.

Gatus не доставит уведомление о падении своего сервера. Для питания, хоста и
домашнего подключения нужна проверка извне.

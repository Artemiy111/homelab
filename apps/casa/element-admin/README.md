# Element Admin

Админ-панель Element для стека Synapse + MAS: пользователи, комнаты, устройства,
сессии, OAuth-клиенты и политики.

## Зачем

После перевода Synapse на MAS админ-API из Element Web недоступен: Element Web
входит compatibility-сессией, а MAS не выдаёт такой сессии скоуп
`urn:synapse:admin:*`. Element Admin — штатный UI: он регистрируется в MAS как
OAuth-клиент и просит админские скоупы.

## Как устроена

Статическая React SPA в nginx. Серверной части нет: браузер сам ходит в
**Synapse Admin API** и **MAS Admin API**, nginx отдаёт файлы.

Discovery при `SERVER_NAME` = apex: `/.well-known/matrix/client` →
`m.homeserver.base_url` → `/_matrix/client/v1/auth_metadata` → issuer MAS. Дальше
динамическая регистрация в MAS, authorization code + PKCE и скоупы
`urn:synapse:admin:*`, `urn:mas:admin`,
`urn:matrix:org.matrix.msc2967.client:api:*`.

Публичные хосты: `element.<домен>/_synapse/admin` и `mas.<домен>/api/admin`.
MAS отдаёт второй, только если в публичном листенере включён ресурс `adminapi`;
без него `/api/admin` отвечает `404`, и половина панели пустая.

## CORS

CORS-middleware не нужен: Synapse отвечает `Access-Control-Allow-Origin: *` на
Admin API, `/_matrix/*` и well-known; MAS ставит `allow_origin(Any)` на Admin
API. Проксировать API через хост панели тоже нельзя: адреса берутся из
well-known и auth_metadata, а не из конфигурации.

## Решения

- **oauth2-proxy перед панелью.** Своей аутентификации у статики нет. Forward-auth
  закрывает UI, но **не** Admin API: они публичны и гейтятся скоупами MAS.
- **Права админа — в MAS.** Признак — `can_request_admin` у пользователя MAS, а
  не флаг `admin` в Synapse.
- **Health-проверка внутренняя.** Публичный `/health` отдаёт редирект на логин,
  поэтому Gatus ходит на `/health` сервиса в кластере.

## Ограничения

- Одна реплика: состояния нет, вторая ничего не даёт.
- Без MAS Admin API панель открывается, но данных MAS не показывает.
- Пользователь без `can_request_admin` получает отказ MAS на скоуп
  `urn:synapse:admin:*`, а не пустую панель.
- Токены в `localStorage`: выход из панели не отзывает токен в MAS.

Проверка и обслуживание — в `RUNBOOK.md`.

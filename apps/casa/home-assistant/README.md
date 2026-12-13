# Home Assistant

Home Assistant Container работает в сети хоста. URL: `https://ha.example.com`.

Сеть хоста нужна для mDNS, SSDP и DHCP. Она надёжнее `macvlan`: физическое
подключение идёт через Wi-Fi, а `macvlan` требует нескольких MAC и не даёт
контейнеру обращаться к хосту.

## Состояние

`configuration.yaml` — read-only из ConfigMap. Автоматизации, база, `.storage` и
`custom_components/` — на персистентном томе.

## Привилегии

Контейнер не привилегированный, без Docker socket, D-Bus и всего `/dev`.
Все capabilities сняты; возвращены:

- `NET_RAW` — DHCP discovery и ICMP;
- `DAC_OVERRIDE` — запись в ops-owned каталоги без подгона владельцев.

`no-new-privileges` включён.

Bluetooth не подключён: вместо `default_config` перечислены его зависимости без
`bluetooth`, чтобы HA не трогал `hci0` без прав. Для Bluetooth нужны
`/run/dbus` и `NET_ADMIN` — последний в сети хоста меняет сеть узла. USB-стик
пробрасывать конкретным `/dev/ttyUSB*`/`ttyACM*`, не привилегированным режимом.

## SSO через Zitadel

Вход только через Zitadel (`id.example.com`) через `hass-oidc-auth`;
пароль отключён (`auth_providers: []`). Интеграция не из HACS: версия
закреплена, релиз лежит в `custom_components/` на томе.

`OIDC_CLIENT_ID` и `OIDC_CLIENT_SECRET` — из `kv/home-assistant/oidc`,
читаются через `!env_var`. Новый пользователь получает обычную учётку; админом
сам не становится.

Онбординг, HACS и восстановление доступа — в `RUNBOOK.md`.

# Technitium (Terraform)

DNS-записи зоны стенда и bootstrap-зоны `cloudflare-dns.com`. Развёртывание
самого сервера — `apps/casa/technitium/`, здесь только записи через HTTP API.
Значения — домен, адрес сервера и список делегирований — в `locals.tf`;
переменных у модуля нет.

## Запуск

```sh
read -rs TECHNITIUM_API_TOKEN
export TECHNITIUM_API_TOKEN

cd infra/casa/terraform/technitium
terraform init
terraform plan
```

## Доступ провайдера

Technitium рекомендует не выпускать токен для `admin`, а завести отдельного
пользователя. Готовится один раз в консоли:

1. **Administration → Users → Add** — пользователь `terraform`, с правом
   View/Modify на нужные зоны.
2. Меню пользователя (справа сверху) → **Create API Token** — имя `terraform`.
   Токен показывается **один раз**, сохранить его.
3. Значение — в Vault, рядом с админским паролем (`kv/technitium/secret`).

## Что управляется

| Ресурс | Запись |
| --- | --- |
| `technitium_record.apex` | `<домен>` A → сервер: wildcard apex не покрывает, а на него ссылается federation delegation Element (`m.server: <домен>:443`) |
| `technitium_record.wildcard` | `*.<домен>` A → сервер |
| `technitium_record.dns` | `dns.<домен>` A → сервер |
| `technitium_record.zone_ns` | apex `NS` зоны → `dns.<домен>`: имя, которым зона объявляет себя авторитетной (см. ниже) |
| `technitium_record.zone_ns_cloudflare` | то же для локальной заглушки зоны `cloudflare-dns.com` |
| `technitium_record.cloudflare_bootstrap_*` | две A-записи зоны `cloudflare-dns.com` (обход DPI, см. `apps/casa/technitium/README.md`) |

Две bootstrap-записи живут в одном RRset, поэтому у них `overwrite = false` —
иначе вторая затирала бы первую.

## Имя сервера в зоне: NS и SOA

Зона объявляет себя авторитетной с каким-то именем сервера. Исторически там
осталось имя контейнера Docker-эпохи (`6ea60cf21452.`), которое не резолвится:
любой, кто спросит у Technitium `NS`/`SOA` зоны, получал мусор — на этом
спотыкался self-check cert-manager'а (`#1441`).

Правильное имя — `dns.<домен>`: внутри дома авторитетен именно Technitium, и это
имя резолвится в него же записью `technitium_record.dns`. Указывать на публичные
NS провайдера нельзя: тогда клиент пойдёт наружу за данными, которых там для
внутренних имён нет — зона split-horizon.

Что в Terraform, а что нет:

| Что | Чем | Почему |
| --- | --- | --- |
| apex `NS` | `technitium_record.zone_ns` и `zone_ns_cloudflare` | тип `NS` провайдер поддерживает, `overwrite = true` заменяет существующий RRset |
| `SOA` | отдельного ресурса нет | на основной зоне Technitium переписал `SOA` сам после смены `NS` (то же имя, serial вырос). На заглушке `cloudflare-dns.com` — не переписал: `NS` там стал `dns.<домен>`, а в `SOA` осталось старое имя. Для заглушки это ни на что не влияет; если понадобится, поле правится в консоли один раз |
| `dnsServerDomain` | руками | в `technitium_server_settings` такого поля нет; влияет только на новые зоны, у существующих имя задано их `NS` |

Проверено на стенде: после `apply` `dig NS <домен>` отдаёт `dns.<домен>.`,
`dig SOA` — `dns.<домен>. hostadmin.<домен>.`, записи `A` зоны не изменились,
публичное делегирование не тронуто.

Проверка:

```sh
dig +short @<адрес Technitium> NS <домен>      # dns.<домен>.
dig +short @<адрес Technitium> SOA <домен>     # dns.<домен>. hostadmin.<домен>. ...
dig +short @1.1.1.1 NS <домен>                 # публичное делегирование не изменилось
```

## Чего модуль не делает

- **Настройки сервера.** Forwarders, blocking, recursion — отдельный этап:
  `technitium_server_settings` — singleton и перезаписывает настройки целиком.
- **STIG-валидатор.** Не включается: для управления одними записями находки
  неинформативны, а `enabled = true` требует ещё блок `categorization`.

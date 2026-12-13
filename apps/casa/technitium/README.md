# Technitium DNS Server

DNS-сервер с веб-интерфейсом, блокировкой рекламы и рекурсией. Заменяет Pi-hole:
слушает `53`. Панель — `https://dns.${DOMAIN}/` за Envoy Gateway.
Wildcard-запись разрешает `${DOMAIN}` и поддомены в `${HOST_IP}`.

## Конфигурация

Записи зоны `${DOMAIN}` (wildcard и `dns`) и bootstrap-зона
`cloudflare-dns.com` описаны в `infra/casa/terraform/technitium`: ручная правка
перезаписывается на следующем `terraform apply`. Зоны, форвардеры и блокировка —
ручные.

`DNS_SERVER_DOMAIN` (не `DNS_SERVER_NAME`) применяется только при первичной
инициализации, когда на томе нет `dns.config`. На живом стенде имя осталось от
Docker-эпохи и видно в `NS`/`SOA`; правка — задача `#1444`.

Рабочая схема — DoH Cloudflare с закреплённым бутстрапом:

```
клиент → Keenetic (system profile → ${HOST_IP}) → Technitium → DoH Cloudflare (закреплённые IP)
```

## Инцидент 2026-08-21

Внешние имена давали `SERVFAIL`, внутренняя зона работала. Причина — глобальный
перехват транзитного DNS на Keenetic: запросы Technitium к форвардерам
возвращались в него же, петля. «Блокировки провайдера» были симптомами. Реально
режутся DoT `:853` и часть IP Cloudflare.

Условия работы:

1. На Keenetic транзитные запросы разрешены (`no dns-proxy intercept enable`,
   затем `system configuration save`).
2. Локальная зона `cloudflare-dns.com` закрепляет бутстрап на незаблокированные
   IP.
3. Клиенты с жёстко прописанным внешним DNS обходят Technitium — осознанный
   trade-off.

## Веб-интерфейс

Панель — `https://dns.${DOMAIN}/`. По умолчанию self-signed сертификат; свой
импортируется в Settings → Certificates.

DNS и UI нельзя публиковать через интернет-роутер. Не добавляйте внешний DNS
вторым в DHCP: клиенты могут обращаться к нему напрямую.

Эксплуатация — в `RUNBOOK.md`.

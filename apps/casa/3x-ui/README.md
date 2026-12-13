# 3x-ui

Веб-панель управления Xray-core: inbound'ы, клиенты, подписки, лимиты и
клиентские конфиги. Поддерживает VLESS, VMess, Trojan, Shadowsocks, WireGuard,
Hysteria2, HTTP/SOCKS и транспорты TCP, WebSocket, gRPC, XHTTP.

Панель даёт полный контроль над прокси-конфигурацией, поэтому наружу не
публикуется: интерфейс доступен только через локальный Envoy Gateway, а Xray
получает один порт `8443` по TCP и UDP. `TZ` приходит из ConfigMap
`homelab-config`, который создаёт платформенный чарт.

## Egress-прокси (8440)

HTTP forward proxy на `XUI_EGRESS_PORT` (по умолчанию `8440`). Xray пересылает
трафик через VLESS на внешний сервер в другой стране. Из кластера адрес —
`xui-egress.3x-ui.svc.cluster.local`.

Порт открыт для namespace `monitoring`, `cert-manager` и `forgejo`
(`NetworkPolicy` `allow-ingress`). С узла путь работает через `externalIPs`; из
LAN и tailnet порт закрыт.

Потребители:

- Gatus — Telegram и проверка доступности прокси;
- cert-manager — API Spaceship, WAF отвечает `403` из этой сети;
- Renovate — реестры и github.com, реестр HashiCorp режет по геолокации;
- mirror-sync — Terraform-провайдеры.

## Аутентификация

Режим `auth: password`, по учётке на потребителя: отзыв и ротация одного не
ломают соседей (ADR 0006). Записи живут в базе панели и заводятся в UI вручную.

| Потребитель | Путь Vault | Ключи | Secret | Namespace |
|---|---|---|---|---|
| Gatus | `kv/3x-ui/@gatus/egress` | `XUI_EGRESS_USERNAME`, `XUI_EGRESS_PASSWORD` | `xui-egress` | `monitoring` |
| dns01-webhook | `kv/3x-ui/@dns01-webhook/egress` | `XUI_EGRESS_*` | `dns01-webhook-egress` | `cert-manager` |
| Renovate | `kv/3x-ui/@renovate/egress` | `username`, `password` | `forgejo-renovate-egress` | `forgejo` |
| mirror-sync | `kv/3x-ui/@mirror-sync/egress` | `username`, `password` | `mirror-sync-egress` | `rustfs` |

Пароль попадает в URL: только буквы, цифры и `-`, `_`, `.`. Символы `@`, `:`,
`/`, `#`, `%` и пробелы ломают разбор.

Запись, созданная при `auth: noauth`, не используется: её пароль
скомпрометирован.

Значение есть в базе панели и в Vault, поэтому ротация — два шага. Порядок — в
`RUNBOOK.md`.

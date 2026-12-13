# Tailscale

Ставится на Fedora-хост и даёт:

- SSH к серверу без белого IPv4 и проброса портов;
- доступ к сервисам на `<node1-ip>`;
- доступ к домашней сети через subnet route `<node1-lan-cidr>`.

Tailscale SSH не включён: используется OpenSSH сервера.

## Локальные DNS-имена

Для адресов `dns.example.com` через tailnet нужен restricted nameserver
(split DNS): domain `example.com`, nameserver `<node1-ip>`. Запросы зоны идут в
Technitium через subnet route, остальные — у обычного резолвера.

Состояние описано в `infra/global/terraform/tailscale`
(`tailscale_dns_configuration`): правка в admin console перезаписывается на
следующем `terraform apply`. Ручные шаги — в `RUNBOOK.md`.

Удалите старые restricted nameserver на прошлый домен и подсеть: иначе узлы
tailnet показывают «Tailscale can't reach the configured DNS servers».

Сервер DNS-настройки не принимает (`--accept-dns=false`): он сам DNS для
`${DOMAIN}`.

# cert-manager

Выпуск и ротация TLS из кластера. Эмитент — Let's Encrypt, challenge — **DNS-01
через свой webhook** (`packages/cert-manager-webhook-dns01`): TXT-запись
публикуется через REST API провайдера. Публичный IP не нужен.

## Провайдеры

На каждую зону — свой `ClusterIssuer` для prod и staging.

| Зона | Провайдер | Вручную |
|---|---|---|
| `biplane.casa` | `spaceship` | только credentials |

## Self-check

cert-manager проверяет, что TXT-запись видна. Для split-horizon зоны цепочка
`resolv.conf → NS зоны` не работает: Technitium отдаёт имя сервера, которое
снаружи не резолвится. Поэтому включены
`--dns01-recursive-nameservers-only` и
`--dns01-recursive-nameservers=1.1.1.1:53,8.8.8.8:53`: проверка видит то же, что
Let's Encrypt.

## Почему DNS-01

Порты 80/443 не проброшены, и нужен wildcard `*.<домен>`. HTTP-01 и TLS-ALPN-01
wildcard не умеют.

## Почему свой webhook

У провайдера RFC2136 **не поддерживает удаление записей**: `update delete`
отвечает `SERVFAIL`, а solver'у удаление нужно в `Present` и `CleanUp`. Webhook
ходит в REST API, где удаление есть.

dynv6 резервирует `_acme-challenge.<домен>` под свой выпуск, поэтому имя
делегируется CNAME на `acme.<домен>`; `challengeRecord` задаёт это имя. У зон без
ограничения TXT пишется прямо в `_acme-challenge.<домен>`.

## Устройство

Оператор ставится Argo с CRD (`crds.enabled: true`), `Prune=false` защищает
кластерные CRD. Webhook — отдельным Application из OCI-чарта.
`ClusterIssuer` и `Certificate` — манифестами юнита.

## Прокси для Spaceship

API Spaceship закрыт WAF: из сети стенда любой запрос получает `403`. Запросы
идут через egress-прокси 3x-ui, подключение задаётся в
`clusters/casa/argocd/platform/dns01-webhook.yaml`
(`provider.spaceship.proxyURL`).

Прокси привязан к провайдеру, а не к поду: `HTTPS_PROXY` действовал бы и на
ротацию wildcard. Прокси общий с Gatus, поэтому его доступность — общая точка
отказа для алертов и ACME. TLS сквозной: прокси не видит содержимое и ключ.

Креды — `kv/3x-ui/@dns01-webhook/egress`, ключи `XUI_EGRESS_USERNAME` и
`XUI_EGRESS_PASSWORD`, Secret `dns01-webhook-egress`. URL собирается в поде из
переменных; в репозитории только имя хоста.

## Алёрты

`VMRule` в `manifests/vmrules.yaml` — срок действия сертификатов истёк или
истекает менее чем через 14 дней при сорвавшемся продлении (`source="vmalert"`).

Установка, секреты, ротация и диагностика — в `RUNBOOK.md`.

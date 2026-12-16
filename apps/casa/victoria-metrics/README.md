# VictoriaMetrics stack

Долгосрочное хранение метрик. Netdata собирает посекундные метрики хоста и
контейнеров, VictoriaMetrics хранит историю. Дашборды строит Grafana
(`apps/casa/grafana/`). VMUI — `https://vm.example.com/` за `oauth2-proxy`.

```
приложения /metrics ─┐
victoriametrics ─────┼──(scrape)──> vmagent ──(remote write)──> victoriametrics <── grafana
vmagent ─────────────┘
```

vmagent забирает `/metrics` приложений напрямую: имена и лейблы без
netdata-префиксов, поэтому готовые дашборды Grafana работают. Netdata
скрейпится только за метриками хоста и контейнеров.

## Сбор

Оператор управляет `VMAgent` и собирает конфиг из ресурсов с меткой
`monitoring: enabled`. `VMServiceScrape` выбираются во всех namespace,
остальные типы — в `monitoring`. Discovery идёт от ServiceAccount с ролью
`vmagent-discovery`; доступ к Secret `vmagent-main` ограничен Role.

| Цель | Как |
|---|---|
| `victoriametrics`, `vmagent`, `envoy-gateway`, `authentik`, `gatus`, `synapse`, `immich`, `livekit`, `tempo`, `glitchtip`, `talk-hpb`, `longhorn`, `trivy-operator` | без аутентификации |
| `local-ai`, `home-assistant`, `uptime-kuma`, `forgejo`, `technitium`, `dawarich`, `stalwart`, `navidrome` | `VMServiceScrape`, креды из Secret |
| kube-apiserver | `VMServiceScrape` по Service `kubernetes` в `default`, job из лейбла `component` |
| coredns | `VMServiceScrape` по Service `kube-dns` в `kube-system`, job из лейбла `k8s-app` |
| CNPG | с подов во всех namespace; базы `template0/1`, `postgres`, `app` отфильтрованы |
| cert-manager | три job'а по Service'ам; pod-discovery по аннотациям не настроен |

kube-apiserver отдаёт `/metrics` на 22 МБ — больше дефолтного лимита vmagent
`-promscrape.maxScrapeSize` (16 МиБ), поэтому в `extraArgs` стоит 32MB. Лимит
проверяется до `metricRelabelConfigs`, так что фильтром его не обойти: поднимать
пришлось сам лимит. В хранение при этом идут только шесть семейств, которые
использует дашборд `kubernetes-system-api-server`, — иначе apiserver добавлял бы
сотни тысяч серий при интервале 30s.

Особые случаи: у `home-assistant` `discoveryRole: service` — под в hostNetwork,
до адреса узла из vmagent нет маршрута. `dawarich` проверяет `Host` по
`APPLICATION_HOSTS`, домен и схема идут заголовками. У `stalwart` Service
называется `mailserver`, имя job сохранено `relabelConfigs`. `navidrome` отдаёт
`/metrics` под basic auth.

## Хранение

Данные — `/storage/apps/victoria-metrics/vmdata`. Retention, порог свободного
места и размер тома заданы в VMSingle и PVC; здесь не дублируются.

Риск: темп роста меняется, и данные могут перестать помещаться. Storage тогда
не принимает запись, новые метрики теряются, старые целы. За местом следят
алерты группы `storage`; реакция — в `RUNBOOK.md`.

## Креды целей

`VMServiceScrape` приложения лежит рядом с его манифестами и применяется его
Application. Secret-ссылки разрешаются в namespace scrape-объекта.
`VaultStaticSecret` для отдельных кредов — рядом, `vaultAuthRef:
monitoring/vso-vmagent`; один путь `kv/<владелец>/@monitoring/<кред>` на кред.

Владельцы: `uptime-kuma`, `dawarich`, `forgejo`, `technitium`, `mailserver`,
`local-ai`, `home-assistant`, `navidrome`. Ротация доезжает без ручных действий:
оператор перечитывает Secret при resync.

`basicAuth.username` — тоже `SecretKeySelector`, литерал не принимается. У
`dawarich` и `stalwart` имя пользователя не credential и лежит в манифесте;
у `navidrome` имя и пароль вместе в `navidrome/@monitoring/metrics`
(`username`, `password`).

## Алёрты

Правила vmalert — `VMRule` в `manifests/vmrules.yaml` (группы `storage` и
`victoria-metrics`), с `source="vmalert"`. Дубли в Grafana — группы `storage` и
`victoria-metrics`; пороги и обоснование — `apps/casa/grafana/README.md`,
раздел «Алёрты».

# VictoriaMetrics stack

Долгосрочное хранение метрик в дополнение к Netdata: Netdata остаётся
сборщиком посекундных метрик хоста и контейнеров, VictoriaMetrics хранит
историю всех сигналов. Дашборды строит Grafana — это отдельный сервис,
см. `apps/casa/grafana/`.

VM и vmagent наружу не публикуются: их UI нужен только для отладки, запросы
идут через Grafana. VMUI доступен по адресу `https://vm.example.com/` за
`oauth2-proxy`.

## Поток метрик

```
приложения /metrics ─┐
victoriametrics ─────┼──(scrape)──> vmagent ──(remote write)──> victoriametrics <── grafana
vmagent ─────────────┘
```

vmagent забирает `/metrics` приложений **напрямую** — оригинальные имена и
лейблы, без netdata-префиксов, поэтому работают готовые дашборды Grafana.
Netdata скрейпится только за метриками хоста и контейнеров.

Оператор управляет vmagent через `VMAgent` и собирает его конфигурацию из
ресурсов скрейпа с меткой `monitoring: enabled`. `VMServiceScrape` выбираются
во всех namespace; остальные типы скрейпов — в namespace `monitoring`. Через `VMServiceScrape`
собираются `kube-state-metrics`, `victoriametrics`, `oauth2-proxy`,
`vmagent`, `local-ai`, `home-assistant`, `uptime-kuma`, `forgejo`,
`technitium`, `dawarich`, `stalwart` и `navidrome`; Service обнаруживается по
меткам, а метрики забираются с его endpoints. У `local-ai`, `home-assistant`,
`uptime-kuma`, `technitium`, `dawarich`, `stalwart` и `navidrome` метка `app`
стоит на самом Service; у `forgejo` Service размечен чартом, а имя job задано
через `jobLabel`. Для `home-assistant` выбран `discoveryRole: service`: под
работает в hostNetwork, endpoint — адрес узла, до которого из пода vmagent нет
маршрута, поэтому скрейп идёт через ClusterIP Service. `dawarich` проверяет
`Host` по `APPLICATION_HOSTS`, поэтому домен и схема передаются заголовками
(`vm_scrape_params.headers`). У `stalwart` Service называется `mailserver`, а
имя job сохранено прежним через `relabelConfigs` (`target_label: job`).
`navidrome` отдаёт метрики на `/metrics` под basic auth
(`ND_PROMETHEUS_PASSWORD`, пользователь фиксированный — `navidrome`, креды в
Vault). `VMServiceScrape`, `VMPodScrape`, `VMNodeScrape` и `VMStaticScrape`
описывают цели сбора. VMAgent выбирает ресурсы с меткой `monitoring: enabled`.
Discovery работает от ServiceAccount vmagent с ролью `vmagent-discovery`.
Доступ к генерируемому оператором Secret конфигурации `vmagent-main` ограничен
отдельной Role в namespace `monitoring`. Credentials целей задаются ссылками на
Secret и читаются оператором. CNPG собирается с подов во всех namespace;
метрики баз `template0`, `template1`, `postgres` и `app` отфильтрованы.

Цели: `victoriametrics`, `vmagent`, `envoy-gateway`, `authentik`,
`gatus`, `synapse`, `immich`, `livekit`, `tempo`, `glitchtip`,
`talk-hpb`, `longhorn`, `trivy-operator` (без аутентификации);
`local-ai`, `home-assistant`, `uptime-kuma`, `forgejo`, `technitium`,
`dawarich`, `stalwart`, `navidrome` (`VMServiceScrape`, креды из Secret).

cert-manager скрейпится отдельными job'ами (`cert-manager`,
`cert-manager-webhook`, `cert-manager-cainjector`) по Service'ам.
Чарт cert-manager развешивает аннотации `prometheus.io/scrape` на своих подах,
но job с pod-discovery по аннотациям в конфиге нет, поэтому цели заданы явно.

## Хранение

Постоянные данные — `/storage/apps/victoria-metrics/vmdata`. Retention и порог
свободного места на томе заданы в VMSingle, размер тома — в PVC.
Значения здесь не дублируются: источник правды — манифесты.

### Ёмкость и retention

Retention, порог свободного места и размер тома выбираются вместе, и расчёт их
согласованности лежит в манифестах, а не здесь.

Независимый от этих значений риск: темп роста метрик меняется, и однажды данные
перестанут помещаться в том — storage перестаёт принимать запись, новые метрики
теряются, уже записанные данные целы. За местом на томах кластера следят алерты
группы `storage` в Grafana; что делать при срабатывании — в `RUNBOOK.md`.

## Креды целей

`VMServiceScrape` приложений лежит рядом с их манифестами и применяется
собственным Argo CD Application в неймспейсе приложения. Secret-ссылки
разрешаются в неймспейсе scrape-объекта. `VaultStaticSecret` для отдельно
поставляемых scrape-кредов живёт рядом с scrape, `vaultAuthRef` —
`monitoring/vso-vmagent`. По одному `VaultStaticSecret` на путь
`kv/<владелец>/@monitoring/<кред>`. Владельцы: `uptime-kuma`, `dawarich`,
`forgejo`, `technitium`, `mailserver`, `local-ai`, `home-assistant`,
`navidrome`. Источник правды — Vault; в кластере каждый кред лежит в своём
Secret, и под каждый отдельная строка в политике `app/vmagent`. Для целей на
`VMServiceScrape` оператор вставляет значение в генерируемый Secret
`vmagent-main` и перечитывает его при периодическом resync (по умолчанию раз в
минуту), поэтому ротация в Vault доезжает до vmagent без ручных действий.

`basicAuth.username` в CRD — тоже `SecretKeySelector`, литерал там не
принимается. У `dawarich` и `stalwart` имя пользователя не credential и лежит в
манифесте, в Secret `vmagent-scrape-users`. У `navidrome` имя и пароль хранятся
в Vault вместе: путь `navidrome/@monitoring/metrics`, ключи `username` и
`password`.

## Алёрты

Правила живут в Grafana (группа `victoria-metrics`), доставляются в ntfy.
Пороги и обоснование — в `apps/casa/grafana/README.md`, раздел
«Алёрты». Реакция на сработавший алерт — в `RUNBOOK.md`.

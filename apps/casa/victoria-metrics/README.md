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
дополнительных scrape jobs и выбранных `VMServiceScrape`. Ресурсы выбираются
во всех namespace по метке `monitoring: enabled`. Через `VMServiceScrape`
собираются `kube-state-metrics`, `victoriametrics`, `oauth2-proxy`, `athens`,
`zot`, `vmagent`, `local-ai`, `home-assistant`, `uptime-kuma`, `forgejo`,
`technitium`, `dawarich` и `stalwart`; Service обнаруживается по меткам, а
метрики забираются с его endpoints. У `local-ai`, `home-assistant`,
`uptime-kuma`, `technitium`, `dawarich` и `stalwart` метка `app` стоит на самом
Service; у `forgejo` Service размечен чартом, а имя job задано через `jobLabel`.
Для `home-assistant` выбран `discoveryRole: service`: под работает в
hostNetwork, endpoint — адрес узла, до которого из пода vmagent нет маршрута,
поэтому скрейп идёт через ClusterIP Service. `dawarich` проверяет `Host` по
`APPLICATION_HOSTS`, поэтому домен и схема передаются заголовками
(`vm_scrape_params.headers`). У `stalwart` Service называется `mailserver`, а
имя job сохранено прежним через `relabelConfigs` (`target_label: job`). Для
`gatus` Kubernetes discovery и перенос меток endpoints описаны непосредственно
в дополнительном scrape-конфиге. Для
discovery ServiceAccount vmagent использует собственный `ClusterRole`
`vmagent-discovery` с доступом на чтение объектов по всему кластеру. Доступ к
Secret конфигурации ограничен отдельной Role в namespace `monitoring`.

Список дополнительных scrape jobs трекается в Git: `config/vmagent/scrape.yml`
и **секретов не содержит**. Креды целей на `VMServiceScrape` заданы ссылками на
Secret: оператор читает их и вставляет значения в генерируемый Secret
`vmagent-main`. Для оставшихся в `scrape.yml` целей значения кредов
подставляются vmagent из окружения по ссылкам `%{VAR}` (env-подстановка в
`-promscrape.config`); окружение приходит из k8s Secrets и ConfigMap.

Цели: `victoriametrics`, `vmagent`, `traefik`, `authentik`,
`gatus`, `synapse`, `immich`, `livekit`, `tempo`, `glitchtip`,
`talk-hpb`, `longhorn`, `trivy-operator` (без аутентификации);
`local-ai`, `home-assistant`, `uptime-kuma`, `forgejo`, `technitium`,
`dawarich`, `stalwart` (`VMServiceScrape`, креды из Secret);
`navidrome` (секретный путь метрик, креды из окружения).

cert-manager скрейпится отдельными job'ами (`cert-manager`,
`cert-manager-webhook`, `cert-manager-cainjector`) по Service'ам.
Чарт cert-manager развешивает аннотации `prometheus.io/scrape` на своих подах,
но job с pod-discovery по аннотациям в конфиге нет, поэтому цели заданы явно.

## Хранение

Постоянные данные — `/storage/apps/victoria-metrics/vmdata`. Retention и порог
свободного места на томе заданы аргументами Deployment, размер тома — в PVC.
Значения здесь не дублируются: источник правды — манифесты.

### Ёмкость и retention

Retention, порог свободного места и размер тома выбираются вместе, и расчёт их
согласованности лежит в манифестах, а не здесь.

Независимый от этих значений риск: темп роста метрик меняется, и однажды данные
перестанут помещаться в том — storage перестаёт принимать запись, новые метрики
теряются, уже записанные данные целы. За местом на томах кластера следят алерты
группы `storage` в Grafana; что делать при срабатывании — в `RUNBOOK.md`.

## Креды целей

`VaultStaticSecret` в неймспейсе `monitoring`, по одному на путь
`kv/<владелец>/@monitoring/<кред>`. Владельцы: `uptime-kuma`, `dawarich`,
`forgejo`, `technitium`, `mailserver`, `local-ai`, `home-assistant`,
`navidrome`. Источник правды — Vault; в кластере каждый кред лежит в своём
Secret, и под каждый отдельная строка в политике `app/vmagent`. Для целей на
`VMServiceScrape` оператор вставляет значение в генерируемый Secret
`vmagent-main` и перечитывает его при периодическом resync (по умолчанию раз в
минуту), поэтому ротация в Vault доезжает до vmagent без ручных действий.

`basicAuth.username` в CRD — тоже `SecretKeySelector`, литерал там не
принимается. Имя пользователя при этом не credential: у `dawarich` и `stalwart`
оно лежит в манифесте, в Secret `vmagent-scrape-users`. Пароли остаются в
Vault.

## Алёрты

Правила живут в Grafana (группа `victoria-metrics`), доставляются в ntfy.
Пороги и обоснование — в `apps/casa/grafana/README.md`, раздел
«Алёрты». Реакция на сработавший алерт — в `RUNBOOK.md`.

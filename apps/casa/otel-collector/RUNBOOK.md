# OpenTelemetry Collector: эксплуатация

## Проверка

Метрики приложений лежат в `job`, равном `service.name` источника:

```sh
kubectl -n monitoring exec deploy/vmsingle-main -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=rustfs_system_process_cpu_usage'
```

`up{job="otel-collector"}` даёт по серии на каждый скрейп-порт: `prometheus`,
`spanmetrics` и `telemetry`. Self-метрики коллектора проверяются отдельно:

```sh
kubectl -n monitoring exec deploy/vmsingle-main -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=otelcol_process_memory_rss'
```

Принятые трейсы (растёт при запросах через Envoy Gateway) видны в Tempo:

```sh
kubectl -n monitoring exec deploy/grafana-deployment -- \
  curl -s 'http://tempo:3200/api/search?limit=5'
```

## Симптомы

| Симптом | Причина и что делать |
| --- | --- |
| в логах `failed to convert metric <имя>: duplicate label names in constant and variable labels` | имя resource-атрибута совпало с лейблом точки данных, метрика не экспортируется. Значит `resource_constant_labels.included` расширили сверх `service.name`/`service.namespace` — вернуть как было |
| `job="rustfs"` пуст, данные лежат в `job="otel-collector"` с `exported_job` | сломался `honorLabels: true` на endpoint'е `prometheus` в `VMServiceScrape` |
| `up{job="otel-collector"}` падает, приложения при этом живы | коллектор не принимает или не отдаёт: порт 4317/4318 закрыт `NetworkPolicy` в `monitoring`, либо упал `memory_limiter` — смотреть `otelcol_receiver_refused_*` и `otelcol_processor_refused_*` |

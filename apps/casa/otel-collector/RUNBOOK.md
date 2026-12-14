# OpenTelemetry Collector: эксплуатация

## Проверка

Метрики приложений приходят в `job`, равном `service.name` источника:

```sh
kubectl -n monitoring exec deploy/vmsingle-main -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=rustfs_system_process_cpu_usage'
```

Self-метрики коллектора скрейпятся отдельно и лежат в `job="otel-collector"`:

```sh
kubectl -n monitoring exec deploy/vmsingle-main -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=otelcol_exporter_queue_size'
```

Принятые трейсы (растёт при запросах через Envoy Gateway) видны в Tempo:

```sh
kubectl -n monitoring exec deploy/grafana-deployment -- \
  curl -s 'http://tempo:3200/api/search?limit=5'
```

## Симптомы

| Симптом | Причина и что делать |
| --- | --- |
| метрики приложений пропали, `up{job="otel-collector"}=1` | remote write не проходит: смотреть `otelcol_exporter_send_failed_metric_points`, `otelcol_exporter_queue_size` и логи коллектора; проверить, что `victoriametrics.monitoring.svc.cluster.local:8428/api/v1/write` отвечает 2xx |
| в сериях снова `pod="otel-collector-…"`, `container="otel-collector"` | вернулся pull: в конфиге появился `prometheus`-экспортёр, а `VMServiceScrape` снова скрейпит коллектор вместо `telemetry` |
| `job` в метриках приложения равен `otel-collector` | не применился `transform/service_labels`: `job` должен приходить из `service.name` |
| `up{job="otel-collector"}` падает, приложения при этом живы | коллектор не принимает или не отдаёт: порт 4317/4318 закрыт `NetworkPolicy` в `monitoring`, либо упал `memory_limiter` — смотреть `otelcol_receiver_refused_*` |

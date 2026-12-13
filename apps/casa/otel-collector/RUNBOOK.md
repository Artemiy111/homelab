# OpenTelemetry Collector: эксплуатация

Проверка по конфигурации; после миграции VictoriaMetrics команды на стенде не проверялись.

## Проверка

Метрики:

```sh
kubectl -n monitoring exec deploy/vmsingle-main -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/label/__name__/values?match[]={job="otel-collector"}'
```

`up{job="otel-collector"}=1` и наличие `rustfs_*` метрик с лейблом
`service_name="rustfs"`.

Принятые трейсы (растёт при запросах через Envoy Gateway) видны в Tempo:

```sh
kubectl -n monitoring exec deploy/grafana-deployment -- \
  curl -s 'http://tempo:3200/api/search?limit=5'
```

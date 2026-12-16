# Loki

Хранилище логов. Принимает push по Loki HTTP API от Alloy и отдаёт логи Grafana
как datasource. Namespace `monitoring`, наружу не публикуется.

Монолит в одном поде (`grafana/loki`), хранение на локальном диске,
индексируются только лейблы.

```
Alloy (DaemonSet) ──push──> loki:3100 <── Grafana
```

Конфиг: `auth_enabled: false`, схема `tsdb`/`v13`, filesystem-хранилище,
retention удаляет старые данные через compactor. PVC `loki-data` на Longhorn,
класс `longhorn-retain`; размер — в манифесте, расширение на месте — в
`RUNBOOK.md`.

## Алёрты

`VMRule` в `manifests/vmrules.yaml` — остановка потока логов и рост активных
серий (`source="vmalert"`).

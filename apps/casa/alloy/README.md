# Grafana Alloy

Агент сбора логов. DaemonSet тянет логи подов своей ноды через API и пушит в
Loki. Выбран вместо Promtail (EOL) и Filebeat/ELK (выведен из эксплуатации).

```
API сервера ──(pods/log)──> alloy ──push──> loki:3100
```

`loki.source.kubernetes` читает `pods/log`, а не файлы `/var/log/pods`: без root,
privileged и hostPath, метаданные пода приходят штатно. `discovery.kubernetes`
фильтрует по `spec.nodeName`, иначе DaemonSet дублировал бы логи кластера.

## Сбор

`discovery.kubernetes` (pod, фильтр по ноде) → `discovery.relabel`
(`namespace`/`pod`/`container`/`node`/`job`) → `loki.source.kubernetes` →
`loki.process "pods"` → `loki.write` в `loki.monitoring.svc:3100`. Логи узла —
`loki.source.journal` → `loki.process "journal"` → `loki.write`.

`loki.process` сначала редактирует секреты (значения после
password/token/…, Bearer, JWT), затем разбирает строки: `level`/`trace_id`/
`span_id` и поля Gatus/klog уходят в structured metadata. Для журнала остаётся
только редакция секретов: строки systemd не разбираются, а `level`, `unit` и
`node` приходят лейблами из `loki.relabel "journal"` (`node` — из `NODE_NAME`).

- имя ноды — через Downward API; контейнер non-root;
- journald: hostPath `/var/log/journal`, `/run/log/journal`, `/etc/machine-id`,
  `supplementalGroups: [190]`;
- RBAC: `pods`/`namespaces`/`nodes` list/watch, `pods/log` get;
- под, Service и RBAC — в `monitoring-system` (`privileged` из-за hostPath
  журналов);
- push в Loki разрешает правило для `monitoring-system`/`app: alloy` на порт
  3100 в NetworkPolicy `allow-ingress` ns `monitoring`.

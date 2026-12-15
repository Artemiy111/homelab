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

## Уровни логов

Поле `level` в structured metadata приводится к каноническому набору
`trace | debug | info | warn | error | fatal`. Регистр опускается, синонимы
сворачиваются: `warning` → `warn`, `err` → `error`, `crit`/`critical`/`emerg`/
`alert`/`panic`/`dpanic` → `fatal`, `notice`/`informational` → `info`. Klog-строки
получают `level` из первой буквы (`I` → `info`, `W` → `warn`, `E` → `error`,
`F` → `fatal`), кроме неё в metadata остаётся `klog_level`. Строки без уровня
поля `level` не получают.

Запросы Loki и алерты фильтруют по каноническим значениям без `(?i)`:
ошибки — `level=~"error|fatal"`, предупреждения и ошибки —
`level=~"warn|error|fatal"`.

- имя ноды — через Downward API; контейнер non-root;
- journald: hostPath `/var/log/journal`, `/run/log/journal`, `/etc/machine-id`,
  `supplementalGroups: [190]`;
- RBAC: `pods`/`namespaces`/`nodes` list/watch, `pods/log` get;
- под, Service и RBAC — в `monitoring-system` (`privileged` из-за hostPath
  журналов);
- push в Loki разрешает правило для `monitoring-system`/`app: alloy` на порт
  3100 в NetworkPolicy `allow-ingress` ns `monitoring`.

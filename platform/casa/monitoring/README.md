# monitoring

Юнит владеет namespace `monitoring` и базовым NetworkPolicy для него:
`default-deny` на ingress плюс явные разрешения. Egress не ограничивается.

Konnectivity agent из `kube-system` может обращаться к VMSingle на TCP 8429:
через него Kubernetes API проксирует запросы Lens к историческим метрикам.
В настройках Lens для управляемого оператором VMSingle выбирается профиль
`VictoriaMetrics` и Service `monitoring/victoriametrics:8428`.

Тот же юнит владеет namespace `monitoring-system` (`privileged`) — туда
вынесены node-exporter и alloy, чьим hostPath-монтам хоста нужен
`privileged`; в `monitoring` остаются grafana, vmagent, vmalert, vmsingle и
прочие, и его лейблы подняты до `restricted`. У `monitoring-system` своя
пара NetworkPolicy: default-deny плюс разрешение vmagent на порты
node-exporter (9100) и alloy (12345).

Namespace обслуживает больше десятка приложений, но правило прежнее: владелец
объявляет свой namespace в своём каталоге, а не отдаёт его потребителям.
Промежуточные middleware Traefik живут отдельно, в
`apps/casa/monitoring-middlewares/`.

До появления этого юнита `namespace.yaml` и `networkpolicy.yaml` лежали в
каталоге без `app.yaml`, и root их не видел: файлы были в git, а Argo о них
не знал. NetworkPolicy в кластере существовали, но без меток
`argocd.argoproj.io/instance` — то есть правились руками и не переживали
удаление. Проверено на стенде 2026-10-11.

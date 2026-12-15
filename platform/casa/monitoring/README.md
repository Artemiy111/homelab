# monitoring

Юнит владеет namespace `monitoring` и базовым NetworkPolicy: `default-deny` на
ingress плюс явные разрешения. Egress не ограничивается.

Konnectivity agent из `kube-system` может обращаться к VMSingle на TCP 8429:
через него API проксирует запросы Lens к историческим метрикам. В Lens для
управляемого VMSingle — профиль `VictoriaMetrics` и Service
`monitoring/victoriametrics:8428`.

Тот же юнит владеет `monitoring-system` (`privileged`): там node-exporter, alloy
и vector. В `monitoring` остаются grafana, vmagent, vmalert, vmsingle,
лейблы `restricted`. У `monitoring-system` своя пара NetworkPolicy:
default-deny плюс vmagent на 9100 (node-exporter), 12345 (alloy) и 9598
(vector).

Владелец объявляет свой namespace в своём каталоге. Политики входа Envoy Gateway —
в `apps/casa/monitoring-middlewares/`.

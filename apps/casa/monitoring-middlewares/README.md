# Политики входа для monitoring

Общие SecurityPolicy и BackendTrafficPolicy защищают HTTPRoute Grafana и
VictoriaMetrics через oauth2-proxy и ограничивают частоту запросов. Заголовки
ответа задаются фильтрами самих маршрутов. Политики относятся к namespace
`monitoring`, где находятся защищённые маршруты.

Юнит также владеет общим ConfigMap `homelab-config`; это исключает конфликт
владения между приложениями, которые разделяют namespace.

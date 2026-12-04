# DB exporters: эксплуатация

Проверка по конфигурации; после миграции VictoriaMetrics команды на стенде не проверялись.

## Проверка экспортеров

Проверка, что все экспортеры живы:

```sh
kubectl get pods -l 'app in (uptime-kuma-mariadb-exporter)'
```

Состояние целей в VictoriaMetrics (ожидаем `1` для всех инстансов):

```sh
kubectl -n monitoring exec deploy/vmsingle-main -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=up{job=~".*-(redis|valkey|broker|mariadb)-exporter"}'
```

Экспортер, вернувший `mysql_up 0` при `up 1`, означает, что сам экспортер жив, но не может подключиться к базе — смотреть его логи:

```sh
kubectl logs deploy/uptime-kuma-mariadb-exporter
```

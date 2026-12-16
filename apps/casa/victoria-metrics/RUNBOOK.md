# VictoriaMetrics: эксплуатация

## Проверка

Наличие целей и их состояние:

```sh
kubectl -n monitoring exec deploy/vmsingle-main -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=up' | grep -o '"job":"[^"]*"'
```

HTTP-маршрут VMUI (ожидаем 302 на oauth2-proxy):

```sh
curl --resolve vm.${DOMAIN}:443:<node1-ip> \
  -o /dev/null -sS -w '%{http_code}\n' \
  https://vm.${DOMAIN}/
```

## Алёрты

Правила живут в `VMRule` в `manifests/vmrules.yaml` (vmalert) и дублируются в
Grafana (группы `victoria-metrics` и `storage`); доставка в ntfy. Пороги и
обоснование — в `apps/casa/grafana/README.md`, раздел «Алёрты». Ниже — что
делать, когда алерт уже сработал.

### `pvc-low-free-space` / `pvc-will-fill-in-3-days`

Свободного места на томе мало, либо прогноз говорит, что оно кончится в
ближайшие дни. Это предупреждение, а не авария: TSDB ещё пишет.

```sh
kubectl exec deploy/vmsingle-main -n monitoring -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=vm_data_size_bytes'
kubectl get pvc victoriametrics-vmdata -n monitoring
```

Смотреть `vm_data_size_bytes` по `type`: `storage/big` — основной объём,
`storage/small` — ещё не слитый буфер, `indexdb/*` — индексы. Расширение PVC
на месте (Longhorn сохраняет UID и данные):

```sh
kubectl patch pvc victoriametrics-vmdata -n monitoring -p \
  '{"spec":{"resources":{"requests":{"storage":"<новый размер, больше текущего>"}}}}'
```

После аварийного расширения внесите тот же размер в `manifests/vmdata.pvc.yaml`
и доставьте изменение через GitOps: у Application включён selfHeal.

Если расширять некуда, снижать retention (см. «Ёмкость и retention» в
`README.md`): измените `spec.retentionPeriod` в VMSingle и доставьте изменение через GitOps.
Оператор перезапустит хранилище; данные переживут перезапуск, но временный
ряд станет короче.

### `vm-pending-rows-backlog`

Очередь несохранённых строк не разгружается. Обычно предшествует
`vm-storage-read-only`: сброс на диск сначала замедляется, потом падает.

```sh
kubectl exec deploy/vmsingle-main -n monitoring -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=vm_pending_rows'
```

Смотреть, растёт ли `type="storage"` монотонно. Если да — места на диске уже
нет, и это ложное «медленно»; лечится расширением PVC.

### `vm-storage-read-only`

Авария: vmagent получает 503 на remote write, новые метрики теряются, уже
записанные данные целы. Подробный разбор — `docs/incidents/
0003-victoriametrics-pvc-read-only.md`.

```sh
kubectl exec deploy/vmsingle-main -n monitoring -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=vm_free_disk_space_bytes'
```

Порядок действий: расширить PVC, дождаться `vm_storage_is_read_only == 0`,
и только после этого `kubectl -n monitoring rollout restart deploy/vmsingle-main`.
Рестарт до расширения не поможет — TSDB снова упрётся в тот же предел.

### `scrape-target-down`

Таргет отвечает, но метрики с него не читаются: 401/403 на `/metrics`, битый
токен, сломанный exporter. Значение `job` в алерте определяется ресурсом скрейпа и обнаруженной целью.

```sh
kubectl exec deploy/vmsingle-main -n monitoring -- wget -qO- \
  'http://127.0.0.1:8429/api/v1/query?query=up'
```

Для цели на CR сначала проверьте, что её вообще выбрал оператор: в статусе
`VMServiceScrape` есть ошибки синхронизации, а в логах оператора — причина
(обычно отсутствующий Secret или неверный ключ).

```sh
kubectl -n monitoring get vmservicescrape
kubectl -n victoria-metrics-operator logs deploy/victoria-metrics-operator --since=10m
```

Если падает сразу много таргетов, ищите общую причину, а не каждый таргот по
отдельности: один и тот же образ экспортера, одна сетевая политика, один
утёкший токен. Разовые обрывы лечатся увеличением окна срабатывания у правила,
а не ослаблением селектора.

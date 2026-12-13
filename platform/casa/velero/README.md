# Velero

Бэкапы Kubernetes-ресурсов и томов: восстановление после отказа, откат и перенос
между кластерами. Контроллер (`Backup`/`Restore`/`Schedule`), node agent и
плагины.

## Решения

- **Не оператор:** официальная форма — Helm-чарт vmware-tanzu. Объекты создаются
  вручную или CLI, состояние следит контроллер.
- **CSI — feature-флаг `EnableCSI`,** не плагин. Бэкап томов через
  VolumeSnapshot API: snapshot-controller и классы Longhorn уже есть.
- **Без `BackupStorageLocation` бэкап невозможен.** Фаза 1 ставит контроллер без
  цели (`backupsEnabled: false`, `snapshotsEnabled: false`), иначе чарт рендерит
  битый default-BSL. Когда появится S3 (rustfs или внешний), BSL и VSL
  включаются в values, credentials — `existingSecret` из Vault.
- **Пути node agent — `/var/lib/k0s/kubelet`,** не `/var/lib/kubelet`.
- **Toleration ко всем taint'ам:** узел один и control-plane.
- **ServiceMonitor/PodMonitor выключены:** CRD prometheus-operator нет. Скрейп
  добавляется вместе с BSL.
- **NetworkPolicy** пускает vmagent к метрикам; pod'ы data mover не изолируются.
- **Server-под непривилегированный;** node-agent — root и hostPath, namespace
  `privileged`.
- **Velero работает с cluster-admin** по природе задачи и видит секреты в
  архивах. Считать его привилегированной точкой входа.

## Чего нет (фаза 1)

- BSL и VSL: бэкапы невозможны, это следующий шаг.
- Расписаний и hook'ов.
- Скрейпа метрик.

Git хранит декларации, но не заменяет бэкап. Проверенное восстановление
Kubernetes-ресурсов и томов пока не описано.

Процедуры — в `RUNBOOK.md`.

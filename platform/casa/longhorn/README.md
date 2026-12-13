# Longhorn (CSI-хранилище в k0s)

Longhorn даёт снапшоты и бэкапы томов, клонирование PVC, расширение, RWX через
share-manager, шифрование, UI и метрики — «взрослый» CSI вместо
`local-path-provisioner`. UI — `https://longhorn.example.com` за oauth2-proxy.

StorageClass по умолчанию не меняется: `local-path` остаётся default, Longhorn
подключается явным `storageClassName`. Класс без суффикса (`longhorn`) — Delete:
том уходит вместе с PVC. `longhorn-retain` явно помечает Retain для того, что
нельзя потерять из-за опечатки в `kubectl delete pvc`. Пока backup target не
настроен, для ценного без бэкапа берите `longhorn-retain`.

## Почему недостаточно `kubectl apply` чарта

1. **`iscsid` не запущен.** На Fedora служба бывает `inactive`, без неё
   iSCSI-тома не подключаются. Плейбук включает и запускает.
2. **SELinux.** `iscsi-initiator-utils` создаёт каталоги в `/var/lib/iscsi` без
   execute-бита, а `container-selinux` не даёт `iscsid_t` `dac_override`. Симптом —
   тома в цикле attach/detach. Плейбук ставит CIL-модуль
   `infra/casa/host/etc/selinux/local_longhorn.cil`.
3. **NFSv4 и `kubeletRootDir`.** NFSv4 нужен для RWX и backup target; k0s держит
   kubelet в `/var/lib/k0s/kubelet`, поэтому задан `csi.kubeletRootDir`.
4. **Отдельного диска нет.** Корень — XFS на LVM, ужать нельзя; данные Longhorn
   лежат на корневой ФС. Поэтому в values понижены
   `storageMinimalAvailablePercentage` и `storageReservedPercentageForDefaultDisk`:
   при дефолтах диск сразу стал бы unschedulable.

## Ограничения одноузлового Longhorn

- **HA нет.** Реплика одна, узел упал — том недоступен. Longhorn взят ради
  CSI-механик и подготовки ко второй ноде.
- `dataLocality: disabled`: локальность реплик имеет смысл при нескольких узлах.
- Падение узла — простой; спасение — restore из бэкапа, а не текущий том.

## Место на диске

Longhorn — thin provisioning: выделяет больше, чем занимает. Данные лежат на
корневой ФС вместе с k0s, etcd и образами, поэтому заполнение корня означает
падение узла. `storageMinimalAvailablePercentage` заставляет диск стать
unschedulable раньше, чем узел упадёт. Держите тома небольшими, пока не появится
отдельный диск; тогда перенесите каталог данных и пересоздайте диск в UI.

## Бэкапы

Снапшот **не** бэкап: цепочка живёт внутри тома, сбой тома уносит и её. Бэкап —
это `backupTarget` в S3 или NFS. Настраивается в Settings → `backup-target` и
`backup-target-credential-secret`, дальше Recurring Jobs (`snapshot` + `backup`).

RustFS живёт на этой же ноде: пока она одна, бэкап в него не защищает от потери
узла. Вторую точку заведите до того, как в Longhorn появится что-то ценное.

## Когда появится вторая нода

1. Прогнать `infra/casa/ansible/host.yml` на новой ноде и открыть порты Longhorn
   в firewalld (`infra/casa/host/k0s/firewalld/`).
2. Добавить ноду с диском (`defaultDataPath` тот же), не из корня.
3. Поднять `numberOfReplicas: "2"` в `manifests/storageclasses.yaml`.
   Существующие тома пересоздать: число реплик живого тома меняется только в UI.
4. Пороги диска читаются при создании диска; для новой ноды глобальные значения
   подойдут.
5. Перевести backup target на внешнюю точку.

Установка, проверка, возврат тома с `Retain`, грабли и удаление — в `RUNBOOK.md`.
Исследование — `docs/research/k8s/storage-classes-and-csi-provisioners.md`.

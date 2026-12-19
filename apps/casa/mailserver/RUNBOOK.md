# Mailserver: эксплуатация

## Управление

Учётные данные администратора Stalwart (логин `admin`): в
секреты сервиса — `STALWART_ADMIN_USER` / `STALWART_ADMIN_PASS`. Первый вход
выполняется через консоль восстановления, которая выдаёт одноразовый URL и
открывает веб-интерфейс администрирования. После
входа задайте пароль администратора сами и заведите пользователей
(Accounts → Add account). Стартовый пароль из секретов служит только для
восстановления.

После создания пустой базы заново настройте почтовые домены и учётные записи,
проверьте сертификаты SMTP/IMAP и опубликованные DNS-записи, включая DKIM.
Ключи DKIM новой базы отличаются от прежних. Учётная запись восстановления
использует `STALWART_RECOVERY_ADMIN` из секрета Vault.

Сертификат `mailserver-tls` выпускает cert-manager. После его обновления
перезапустите Deployment `mailserver`, чтобы Stalwart перечитал файлы
сертификата из `/etc/stalwart-tls`.

## Телеметрия

Метрики и трассировки отправляются по OTLP/HTTP в
`http://otel-collector.monitoring.svc.cluster.local:4318`, далее — в
VictoriaMetrics и Tempo. Логи Stalwart на уровне `info` собирает Alloy из stdout;
экспорт логов по OTLP отключён. Vmagent проверяет `/metrics/prometheus` по
Basic Auth, но не сохраняет его метрики повторно. Пароль берётся из файла
`/var/run/secrets/stalwart-metrics/password`, смонтированного из `mailserver-metrics`.

Почтовый домен, имя сервера, настройки метрик, OTLP-трейсера и сертификата объявлены в
`manifests/config/plan.ndjson`. Argo CD после полной синхронизации запускает
`stalwart-cli apply` и затем `ReloadSettings`. План обновляет выбранные объекты
в базе Stalwart и не управляет почтовыми ящиками. Пароль администратора
передаётся задаче из Secret `mailserver-admin`; значения паролей в плане нет.

Проверка: статус Application `mailserver`, задачи `mailserver-config-apply` и
`mailserver-config-reload`, цель `stalwart` в vmagent и метрики в VictoriaMetrics.
Ошибки задач видны в их статусе и логах. После ротации пароля метрик выполните
`ReloadSettings`: смонтированный Secret обновляется отдельно от конфигурации.
Частичная синхронизация Argo CD не запускает PostSync hooks. Изменения в UI
не определяются Argo CD как drift; для повторного применения выполните полную
синхронизацию Application. При смене адреса OTLP удалите старый трассировщик
вручную: адрес является ключом его поиска в плане.

OTLP-трейсер использует `debug` и список событий из плана; сырые команды и тела
запросов в него не включены. История метрик и трассировок в интерфейсе Stalwart
доступна только в Enterprise; кластер хранит их в VictoriaMetrics и Tempo.

В VictoriaMetrics метрики OTLP имеют `job="mailserver/stalwart"`.
Проверка доступности endpoint остаётся с `job="stalwart"` и метрикой `up`.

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

Настройки хранятся в базе Stalwart. В Metrics → Prometheus задайте тип `Enabled`,
пользователя `metrics` и пароль типа `File` с указанным путём. В Tracers добавьте
`OtelHttp` с адресом коллектора, включёнными spans и выключенными logs. После
изменения настроек и ротации пароля выполните reload настроек Stalwart и проверьте
цель `stalwart` в vmagent. История метрик и трассировок в интерфейсе Stalwart
доступна только в Enterprise; кластер хранит их в VictoriaMetrics и Tempo.

В Metrics → OpenTelemetry Collector выберите `HTTP` и укажите адрес коллектора
без суффикса `/v1/metrics`. Интервал экспорта — 60 секунд.

Для трассировок уровень OTLP-трейсера — `debug` с политикой `include`. В список
входят `smtp.connection-start`, `smtp.connection-end`, `smtp.ehlo`, `smtp.error`,
`imap.connection-start`, `imap.connection-end`, `imap.noop`,
`http.connection-start`, `http.connection-end`, `http.error`,
`delivery.attempt-start`, `delivery.attempt-end`, `delivery.delivered` и
`delivery.connect-error`. Это позволяет формировать spans, не включая сырые
команды и тела запросов. В Tempo сервис обозначен как `stalwart`.

В VictoriaMetrics метрики OTLP имеют `job="mailserver/stalwart"`.
Проверка доступности endpoint остаётся с `job="stalwart"` и метрикой `up`.

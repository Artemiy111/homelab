# Stalwart (Terraform)

Домен, сертификат, системные настройки, HTTP/CORS, метрики и OTLP-трассировщик
Stalwart. Почтовые ящики, пользователи и остальные настройки остаются в базе
Stalwart; модуль ими не управляет.

| Ресурс | Что фиксирует |
| --- | --- |
| `stalwart_http.mail` | permissive CORS для браузерных JMAP-клиентов (Bulwark) |
| `stalwart_domain.mail` | почтовый домен `local.domain` |
| `stalwart_certificate.mail` | пути к сертификату и ключу в `/etc/stalwart-tls` |
| `stalwart_metrics.mail` | Prometheus с Basic Auth из файла и OTLP-экспорт метрик |
| `stalwart_tracer_otel_http.otel` | OTLP-экспорт трассировок и список событий |
| `stalwart_system_settings.mail` | домен и сертификат по умолчанию, `default_hostname` |

## Запуск

С macOS провайдер ходит в `https://mailserver.<домен>`, поэтому нужен маршрут в
домашнюю сеть (Tailscale). Перед `init` и `plan` задаются креды бэкенда state и
администратора Stalwart.

`AWS_ACCESS_KEY_ID` и `AWS_SECRET_ACCESS_KEY` — из Vault
`kv/rustfs/credentials`, ключи `RUSTFS_ACCESS_KEY` и `RUSTFS_SECRET_KEY`.
`STALWART_USER=admin`, `STALWART_PASSWORD` — из Vault `kv/mailserver/admin`,
ключ `STALWART_ADMIN_PASS`. Пароль вводится без истории оболочки:

```sh macOS
cd infra/casa/terraform/stalwart
export STALWART_USER=admin
read -rs STALWART_PASSWORD && echo
export STALWART_PASSWORD
terraform init
terraform plan
```

Endpoint в блоке `provider` собран из `local.domain`; `STALWART_URL` задавать не
нужно. Домен объявлен в `locals` в `main.tf`, отдельного `terraform.tfvars` нет.

## Секреты

Пароль администратора передаётся провайдеру только через переменные окружения,
в блок `provider` не пишется. Сертификат, приватный ключ и пароль метрик заданы
в ресурсах путями к файлам (`File`), а не значениями, поэтому в Terraform state
секреты не попадают. Сертификат и ключ монтируются в под из Secret
`mailserver-tls`, пароль метрик — из `mailserver-metrics`.

## Импорт

`imports.tf` переносит в state уже существующие объекты сервера. Блоки
идемпотентны и остаются в репозитории.

| Ресурс | Id |
| --- | --- |
| `stalwart_http.mail` | `singleton` |
| `stalwart_domain.mail` | `b` |
| `stalwart_certificate.mail` | `jucmg7tuaaab` |
| `stalwart_metrics.mail` | `singleton` |
| `stalwart_tracer_otel_http.otel` | `jucorg1uaaab` |
| `stalwart_system_settings.mail` | `singleton` |

```sh macOS
terraform init
terraform plan
terraform apply
terraform plan
```

Первый `plan` показывает импорт, после `apply` план обязан быть пустым.
Стандартный трассировщик `Stdout` (`juck9xo7aaaa`) в модуль не входит и остаётся
неуправляемым.

## Телеметрия и сертификат

Метрики и трассировки отправляются по OTLP/HTTP в
`http://otel-collector.monitoring.svc.cluster.local:4318`, далее — в
VictoriaMetrics и Tempo. Логи Stalwart на уровне `info` собирает Alloy из stdout;
экспорт логов по OTLP выключен. Prometheus-эндпоинт `/metrics/prometheus` закрыт
Basic Auth, метрики с него в VictoriaMetrics не сохраняются.

Модуль хранит пути к файлам сертификата, но не их содержимое. После обновления
сертификата cert-manager перезапустите Deployment `mailserver`, чтобы Stalwart
перечитал `/etc/stalwart-tls`. После ротации пароля метрик перезапустите
Deployment по той же причине: содержимое смонтированного Secret не меняет
конфигурацию Terraform.

## Ограничения

- **Почтовые ящики, пользователи и DNS-записи** вне модуля.
- **Изменения в веб-интерфейсе** по управляемым объектам Terraform увидит как
  drift на следующем `plan` и вернёт к конфигурации модуля.
- **Один сервер.** Endpoint и импортированные Id относятся к текущему
  инстансу Stalwart; при пересоздании базы модуль нужно переимпортировать.

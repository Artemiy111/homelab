# Element / Matrix

Element — web-клиент Matrix, Synapse — его homeserver. Element Call работает на
MatrixRTC с LiveKit SFU: звонок идёт и из LAN/tailnet, и из интернета — signalling
через общий HTTPS-вход, медиа внешних клиентов через TURN over TLS на том же
`443`.

Envoy Gateway маршрутизирует HTTP(S): корень домена ведёт в Element Web,
`/_matrix` — в Synapse, `/livekit/sfu` — в LiveKit, `/livekit/jwt` — в
MatrixRTC authorization service.

`/.well-known/matrix/client` Synapse отдаёт и на apex-домене Matrix ID, и на
`element.example.com`: клиенту, которому назвали второй, иначе отвечает Element
Web (`404`) и теряется `org.matrix.msc4143.rtc_foci` — адрес LiveKit, по
которому Element находит сервер звонков.

Там же публикуется Matrix Federation delegation на HTTPS-порт `443`; он нужен
MatrixRTC authorization service, чтобы проверить OpenID-токен пользователя у
Synapse. Delegation ссылается на apex-домен, поэтому apex обязан резолвиться
(A-запись в Technitium) и иметь маршрут `/_matrix`.

## Звонки из интернета

Внешнему клиенту недостаточно дотянуться до signalling: медиа LiveKit идёт по
UDP-диапазону, который наружу не публикуется. Поэтому внешний клиент получает от
SFU TURN-сервер, и его медиа-трафик идёт через relay на домашнем узле.

Адрес TURN приходит из ответа SFU, а не из `/voip/turnServer`: Element Call
строит ICE из того, что отдал LiveKit. Поэтому TURN прописан в
`rtc.turn_servers` и указывает на coturn с тем же `static-auth-secret`, что у
Synapse, — учётные данные SFU подписывает сам.

Порт `443` уже опубликован балансировщиком: TLS не терминируется на входе,
`casa-edge` различает соединения по SNI и уводит `turn.<домен>` на TLS-порт
coturn в обход Envoy Gateway. В `rtc.turn_servers` порт указан как `443`, хотя
внутри coturn слушает другой: публичный и внутренний расходятся, и SNI —
единственное, что их сводит.

LiveKit рекламирует LAN-адрес узла (`status.hostIP`), а не публичный IP, — для
стабильных звонков из LAN/Tailscale. TURN-серверы в `homeserver.yaml` заданы
литералом: конфиг Synapse статический, и адрес узла в нём задублирован. При
переезде узла его правят вместе с `externalIPs` Envoy Gateway.

Сертификат для coturn — отдельный `Certificate` на `turn.<домен>` в namespace
юнита, а не wildcard из `envoy-gateway-system`: Secret нельзя смонтировать в
другой namespace. Выпуск идёт тем же DNS-01 эмитентом.

## Учётные записи

Публичная регистрация выключена. Учётка появляется при первом входе через
OIDC-провайдера (localpart из email) либо через shared-secret регистрацию; прав
администратора она не получает.

Администратора нельзя объявить конфигом: флаг `admin` ставится при создании
учётки или через Admin API. Поэтому администратор — учётка, созданная бутстрапом
до первого входа через провайдера. Job для этого не заводится: он умеет только
создавать учётку и требует пароль администратора. Администратор живёт в базе
`synapse`, и пересоздание базы требует повторить бутстрап.

## Обслуживание

Секреты приходят из Vault тремя путями: `element/db`, `element/secrets`,
`element/oidc`. Приложения читают их файлами: Synapse — через `*_path`,
`matrix-rtc-auth` — через `LIVEKIT_*_FROM_FILE`, LiveKit — через `key_file`.

Два исключения:

- **coturn** не умеет `*_FILE`: `turnserver.conf` целиком рендерит оператор
  секретов из Vault. В git лежит шаблон.
- **Пароль Postgres у Synapse** остаётся `PGPASSWORD`: у Synapse нет
  `password_path`, а libpq-овский `passfile` принимает только файл с правами
  `0600`, недостижимыми на secret-томе.

Ротацию в Vault поды переживают перекатом: файлы читаются на старте процесса.

База `synapse` живёт в общем кластере CNPG `shared`; роль и база объявлены в
`platform/casa/cnpg/`, пароль — `kv/element/db`.

Push-уведомления Sygnal не настроены: нужны реальные FCM credentials.

Первый администратор и проверка — в `RUNBOOK.md`.

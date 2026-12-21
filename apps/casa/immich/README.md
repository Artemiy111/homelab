# Immich

Фотографии и видео. Пароль БД приходит из Vault через External Secrets Operator.

Внешние медиатеки (личная и семейная) подключены только для чтения как
статические `local` PV: node affinity указывает на узел, где лежат каталоги.

## База

Выделенный кластер CloudNativePG `immich-db` объявлен в этом юните. Причина —
VectorChord: он подключается через `shared_preload_libraries`, параметр
**кластера**, и в общем кластере грузился бы во все базы. Расширение приезжает
образом (Image Volume Extensions): в `Cluster` — что смонтировать, в `Database` —
что выполнить (`CREATE EXTENSION`). Образ `standard`, потому что vchord тянет
pgvector, которого в `minimal` нет.

## Системный конфиг: файл в git, а не Terraform

`IMMICH_CONFIG_FILE` указывает на ConfigMap из
`manifests/config/system-config.yaml`. В git лежат только отличия от дефолтов:
`defaults` и схема живут в образе, файл мержится поверх и проверяется
`AdminConfigDto.schema` при старте.

Конфиг в БД приложения не годится: смена домена стенда прошла мимо
`system_metadata`, `oauth.issuerUrl` остался на старом домене, и войти было
нельзя.

Почему не Terraform и не `PUT /system-config`:

- запрос принимает `AdminConfigDto` целиком — отправка только `oauth` затрёт
  остальные настройки;
- авторизация — только API-ключ админа с доступом ко всей библиотеке;
- весь конфиг попадал бы в state открытым текстом.

Цена: настройки в интерфейсе read-only; Immich читает файл только при старте,
поэтому правка конфига — перезапуск пода (имя ConfigMap меняется с хешем, под
перекатывает Argo); ошибка в YAML не даёт серверу стартовать.

Секретов в файле нет: `oauth.clientSecret` не используется — приложение `immich`
объявлено в Zitadel public-клиентом (`OIDC_AUTH_METHOD_TYPE_NONE`).

## Роль `admin` из Zitadel

`roleClaim: role` заставляет Immich читать claim `role` из токена. Claim кладёт
action `addRole` (`infra/casa/terraform/zitadel/actions.tf`) на триггере
`PRE_USERINFO_CREATION` в потоке `CUSTOMISE_TOKEN`. `admin` даёт админ-права,
`user` — обычный доступ;
`autoRegister` создаёт пользователя при первом входе.

## Ревизия ML-моделей

`MACHINE_LEARNING_MODEL_REVISION=v2` выбирает ветку в HF-репозиториях
`immich-app/<модель>`: ревизия уходит в `snapshot_download`, это ветка модели, а
не версия образа. `v2` — тот же каталог в оптимизированном формате: меньше
памяти и времени на инференс при совпадающих выводах, задачи перезапускать не
нужно.

У OCR на `main` другой источник: модель тянется реестром `rapidocr`, а на `v2` —
из HF. Поэтому пустая ветка `main` в OCR-репозиториях ни о чём не говорит.

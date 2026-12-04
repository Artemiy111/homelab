# GlitchTip: эксплуатация

## Проверка

```sh
curl --resolve glitchtip.example.com:443:<node1-ip> \
  -o /dev/null -sS -w '%{http_code}\n' \
  https://glitchtip.example.com/
```

Ожидается `200`.

```sh
curl --resolve glitchtip.example.com:443:<node1-ip> -sS \
  https://glitchtip.example.com/api/settings/ | jq -r '.socialApps[] | [.provider, .name] | @tsv'
```

Ожидается строка `zitadel` — `Zitadel`: `SocialApp` на месте, и форма входа
предлагает провайдера.

```sh
kubectl -n glitchtip get pods
kubectl -n glitchtip logs deploy/glitchtip -c migrate --tail=5
```

Ожидается `Ready` у web и valkey; в логах init-контейнера —
`Partition maintenance complete` и `OIDC: Zitadel application is up to date`.

## Обновление версии

Renovate поднимает мажор образа вместе с дайджестом, Argo накатывает под. Мажор
читается по release notes: 7.0 требует PostgreSQL 15+ (в CNPG `shared` — 18),
не запускает отдельный worker и отвергает `SERVER_ROLE`, а старые имена
переменных retention игнорирует и удаляет старые события.

После синка:

```sh
kubectl -n glitchtip rollout status deploy/glitchtip --timeout=300s
kubectl -n glitchtip logs deploy/glitchtip -c migrate --tail=20
```

Ожидается `successfully rolled out`; в логах — применённые миграции,
`Partition maintenance complete` и `OIDC: Zitadel application is up to date`.
Неудачная миграция видна как `Error` у init-контейнера и рестарт пода; тогда
база пересоздаётся по разделу ниже.

Регрессии после мажора, которых не видно по health:

- вход через Zitadel — строка `zitadel` в `/api/settings/` и кнопка на странице
  входа;
- загрузка source maps из `petri-nets` — счётчик в разделе «Загруженные
  артефакты» растёт;
- API-токен: с 7.0 скоупы сверяются с ролью владельца, поэтому
  `sourcemaps-token` может потребовать перевыпуска с теми же скоупами.

## Первый вход и администратор

Вход через Zitadel администратора не создаёт: allauth заводит пользователя с
непригодным паролем (`set_unusable_password`), поэтому форма входа в `/admin/`
для него не работает. Права выдаются уже существующей учётке, а в админку
пускает та же сессия Zitadel — Django проверяет только `is_active` и `is_staff`.

1. Войти на страницу входа кнопкой Zitadel: пользователь создастся сам.
2. Выдать права по адресу из его профиля:

```sh
kubectl -n glitchtip exec -i deploy/glitchtip -c glitchtip -- ./manage.py shell <<'PY'
from apps.users.models import User

user = User.objects.get(email="<email>")
user.is_staff = True
user.is_superuser = True
user.save(update_fields=["is_staff", "is_superuser"])
print(user.email, user.is_staff, user.is_superuser)
PY
```

Ожидается `<email> True True`.

3. Открыть `/admin/` в том же браузере, где уже выполнен вход. Перелогин не
   нужен: пользователь читается из базы на каждый запрос.

`./manage.py createsuperuser` тут не нужен и заводит отдельную локальную учётку
с паролем: она не связана с Zitadel, а пароль обходит SSO и его MFA.

Пока в базе нет ни одного пользователя, GlitchTip открывает и регистрацию по
паролю (`enableUserRegistration` в `/api/settings/`), после первого — закрывает.

## Загруженные артефакты

Source maps и DIF складываются в том `glitchtip-uploads`, смонтированный в web.
Проверка, что артефакт доехал:

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n databases exec shared-1 -- \
  psql -U postgres -d glitchtip -Atc "select count(*) from sourcecode_debugsymbolbundle"
```

Ноль после успешной загрузки означает, что сломан assemble. Смотреть логи:

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n glitchtip logs deploy/glitchtip --since=15m | grep -iE "assemble|FileNotFoundError"
```

`FileNotFoundError` на `/code/uploads/file_blobs/...` значит, что задача сборки
попала в под без чанков: том `ReadWriteOnce`, и при нескольких репликах воркер
выбирает любую из них. Лечится RWX или S3-хранилищем, а не повторной загрузкой.

## Пересоздание базы с нуля

Это разрушительное пересоздание пустой базы, не восстановление: без проверенной
резервной копии будут потеряны учётные записи, проекты и события. `FLUSHALL`
ниже удаляет данные Valkey, включая сессии и очередь. Перед выполнением
проверьте резервные копии и последствия для потребителей.

Порядок важен. `Database` не следит за дрейфом: если базу удалить из PostgreSQL,
объект останется `applied: true` и база не появится. И `databaseReclaimPolicy:
retain` означает, что удаление объекта базу не уносит. Поэтому сначала `DROP`,
потом пересоздание объекта:

```sh
kubectl -n databases exec shared-1 -c postgres -- \
  psql -U postgres -d postgres -c 'DROP DATABASE glitchtip WITH (FORCE);'
kubectl -n databases delete databases.postgresql.cnpg.io/glitchtip
kubectl -n databases get databases.postgresql.cnpg.io/glitchtip
```

Дождитесь восстановления объекта через GitOps и `APPLIED true`. Имя ресурса пишется с группой: короткое `database`
резолвится в CRD MariaDB.

Схему накатывает init-контейнер при старте пода, поэтому запущенные поды надо
пересоздать — до этого web отвечает `5xx`:

```sh
kubectl -n glitchtip delete pod -l app=glitchtip
kubectl -n glitchtip wait --for=condition=Ready pod -l app=glitchtip --timeout=300s
```

Сессии и очередь Valkey ссылаются на удалённые строки, поэтому чистится и он:

```sh
kubectl -n glitchtip exec deploy/glitchtip-valkey -- redis-cli FLUSHALL
```

Проверка, что база пустая и живая:

```sh
kubectl -n databases exec shared-1 -c postgres -- \
  psql -U postgres -d glitchtip -Atc \
  'select (select count(*) from users_user), (select count(*) from django_migrations)'
```

Ожидается `0|169` или больше (число миграций растёт с версией образа). После
первого входа первое число — `1`. Дальше — раздел «Проверка».

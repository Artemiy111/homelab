# Authentik: эксплуатация

## Первый запуск

Пустая база (новый инстанс или стирание данных по процедуре ниже) открывает
первичную настройку сама. Откройте
`https://auth.example.com/if/flow/initial-setup/` и задайте пароль встроенному
администратору `akadmin`. Не меняйте `AUTHENTIK_SECRET_KEY`: это приведёт к
завершению активных сессий.

## Вход только по passkey

1. В админ-интерфейсе создайте WebAuthn Authenticator setup stage с
   `Resident key requirement: Required` и зарегистрируйте passkey через
   пользовательские настройки `akadmin`.
2. Создайте отдельный Authentication flow: WebAuthn Authenticator Validation
   stage (device class `webauthn`, `Not configured action: Deny`) → User Login
   stage.
3. Назначьте этот flow как default authentication flow и удалите либо отвяжите
   Password stage из всех доступных authentication flows. Не оставляйте
   passwordless flow только ссылкой на обычной форме входа: обычный flow должен
   быть недоступен, иначе пароль останется альтернативой.
4. В отдельном браузерном профиле проверьте вход по passkey, и лишь затем
   завершите текущую сессию администратора.

## Проверка

```sh
curl --resolve auth.example.com:443:<node1-ip> \
  -fsS https://auth.example.com/-/health/ready/
```

Endpoint `/-/health/ready/` возвращает `200`, когда Authentik может подключиться
к PostgreSQL. Страница `/if/flow/initial-setup/` отвечает `200` только на пустой
базе: если она отдаёт форму после входа, база не пуста.

## Обновление

Чарт и образ обновляются одним PR: `targetRevision` чарта в Application и
`global.image` в values. Порядок важен, потому что схему мигрирует сам сервер
при старте:

1. Прочитайте release notes и убедитесь, что обновление не перескакивает мажор.
2. Сделайте dump базы Authentik (CNPG) — откат мажорного обновления возможен
   только восстановлением дампа, обратных миграций нет.
3. Обновите тег и digest образа и версию чарта, откройте PR.
4. После синхронизации Argo проверьте поды, `/-/health/ready/` и вход.

Откат — предыдущая версия чарта и образа плюс восстановление дампа, если
миграции уже применились.

## Переустановка с пустой базой

Теряются все данные Authentik: пользователи, пароли, passkey, приложения,
ключи подписи, токены. Сама роль и база в CNPG остаются, стирается только их
содержимое.

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n databases exec shared-1 -c postgres -- \
  psql -U postgres -d authentik -c \
  'DROP SCHEMA public CASCADE; CREATE SCHEMA public AUTHORIZATION authentik;'

KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n authentik rollout restart \
  deploy/authentik-server deploy/authentik-worker
```

Пока схема пуста, работающий сервер отвечает ошибками — это ожидаемо, рестарт в
той же процедуре поднимает его на чистой базе: при старте прогоняются миграции и
снова открывается первичная настройка. PVC у юнита нет, дополнительно удалять
нечего.

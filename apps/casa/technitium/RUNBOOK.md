# Technitium DNS Server: эксплуатация

## Перед запуском

Убедиться, что порт 53 не занят другим сервисом хоста:

```sh
sudo ss -lntup | grep ':53 '
```

Затем в настройках DHCP роутера указать `${HOST_IP}` как DNS-сервер. После
изменения настройки обновить DHCP-аренду на клиентах.

## Добавление зоны для homelab

### Через веб-интерфейс

Открыть `https://dns.${DOMAIN}/` (через Envoy Gateway). Войти под `admin`; пароль
берётся из Vault (`kv/technitium/secret`, `TECHNITIUM_ADMIN_PASSWORD`).

1. Zones → New Zone → Primary → ввести `${DOMAIN}`.
2. Добавить A-запись: Name `*`, Value `${HOST_IP}`, TTL `3600`.

## Настройка upstream-резолверов

Рабочая схема описана в README. Настраивайте резолвер через веб-интерфейс;
проверенной процедуры API без передачи учётных данных в аргументах команды
здесь нет.

После изменения форвардеров нужно перезапустить Technitium: подключение к
форвардеру кэшируется вместе с его IP.

Проверка здоровья схемы:

```sh
dig @${HOST_IP} cloudflare-dns.com +short   # должны вернуться закреплённые IP
dig @${HOST_IP} google.com +short           # внешние имена
```

Проверка, что узел ходит в Technitium не только явным `dig @${HOST_IP}`, но и
своим резолвером (иначе pull образов держится на кэше systemd-resolved, а новое
имя в зоне не разрешится):

```sh
resolvectl query --cache=no probe-$(date +%s).${DOMAIN}
```

Ожидается `${HOST_IP}`. Резолверы узла задаёт Ansible-роль `resolver`; если
запрос уходит в роутер, роль не применена.

## Обновление

`strategy: Recreate`: старый под удаляется до того, как скачается новый образ, а
образ тянется с `registry-1.docker.io` — имя резолвит сам Technitium. Если
резолвер узла зависит от него же, новый под не стартует, и вместе с ним
пропадает DNS всей сети (docs/incidents/0012). Поэтому образ оказывается на
узле **до** merge:

1. Скачать образ подом, который использует тот же kubelet и ничего не делает:

   ```sh
   kubectl run preload --image=technitium/dns-server:<версия> --restart=Never -- sleep 3600
   kubectl wait --for=condition=Ready pod/preload --timeout=5m
   kubectl delete pod preload
   ```

2. Убедиться, что узел резолвит внешние имена без кластера:

   ```sh
   dig +short registry-1.docker.io
   ```

3. Смержить PR и дождаться роллаута:

   ```sh
   kubectl -n technitium rollout status deploy/technitium
   ```

4. Проверить, что DNS сети вернулся: `dig @${HOST_IP} google.com +short`.

## Сброс пароля администратора

ENV `DNS_ADMIN_PASSWORD` применяется только при первичной инициализации.
Сброс существующего пароля: удалить `auth.config` в каталоге данных сервиса
(`/storage/apps/technitium/etc/auth.config`) — учётка пересоздастся как
`admin/admin`.

Затем сменить пароль через API (`api/user/changePassword` с параметрами
`token`, `pass` — старый, `newPass` — новый) и записать новый в Vault
(`kv/technitium/secret`).

## Блокировка рекламы

Technitium поддерживает встроенную блокировку. Для включения:

1. Settings → Apps → Enable Blocking App.
2. Добавить источники списков (например, Steven Black's unified hosts).

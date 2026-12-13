# High Performance Backend для Nextcloud Talk

Официальный all-in-one контейнер `aio-talk`: spreed-signaling
(`/standalone-signaling`), Janus MCU/SFU, NATS и eturnal TURN/STUN. Медиа идёт
через сервер, а не P2P: качество не зависит от слабого участника, а большим
звонкам хватает одного восходящего потока.

Signaling — `https://talk-signaling.example.com/standalone-signaling`,
TURN/STUN — `<node1-ip>:3478`.

## Топология

- Signaling через Envoy Gateway: `Host(talk-signaling.*) +
  PathPrefix(/standalone-signaling)` → контейнер `:8081`.
- `3478` (tcp+udp) привязан к `<node1-ip>`.
- Wildcard-запись Pi-hole и сертификат Envoy Gateway уже покрывают поддомен.

## Настройка

HPB регистрируется в Talk (signaling, STUN, TURN). `SIGNALING_SECRET` и
`TURN_SECRET` — в Vault (`kv/talk-hpb/secret`).

## Сеть

- TCP `443` терминируется на Envoy Gateway и ведёт на `8081`.
- eturnal получает `3478`; relay-адрес патчится на `HOST_IP`, потому что
  `hostname -i` даёт внутренний IP контейнера.
- Диапазон relay — `TALK_RELAY_MIN_PORT..MAX_PORT`, ниже эпифемеральных портов
  ядра; тот же диапазон публикуется (udp+tcp).
- `whitelist_peers` — `TALK_RELAY_NETWORK`.
- `janus.jcfg` патчится: `turn_server` → `127.0.0.1`, чтобы не было hairpin NAT.

При изменении `TALK_RELAY_MIN/MAX_PORT` синхронно менять публикуемый диапазон.
SELinux и firewalld не отключать. Внешним клиентам нужен проброс `3478/udp` и
relay-диапазона на роутере.

Максимальный битрейт — `TALK_MAX_STREAM_BITRATE` и `TALK_MAX_SCREEN_BITRATE`,
задаются в секретах и применяются в signaling и Janus.

Firewall и проверка — в `RUNBOOK.md`.

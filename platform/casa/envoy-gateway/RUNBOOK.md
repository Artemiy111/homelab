# Диагностика Envoy Gateway

Процедуры ниже описывают ожидаемое состояние конфигурации и требуют проверки на
стенде после миграции.

```sh
kubectl -n envoy-gateway-system get gateway homelab
kubectl get httproute -A
kubectl get securitypolicy,backendtrafficpolicy -A
kubectl -n envoy-gateway-system get certificates
kubectl -n envoy-gateway-system get deploy,svc,pods
```

У Gateway ожидаются условия `Accepted` и `Programmed`; у маршрутов и политик —
`Accepted`, а у ссылок маршрутов — `ResolvedRefs`. При ошибке используйте
`kubectl describe` для соответствующего ресурса. У Service прокси должен быть
адрес узла в `externalIPs`; у сертификата — `Ready=True`.

Для проверки входа с клиента, имеющего доступ к узлу:

```sh
curl -I --resolve uptime.example.com:80:<node-ip> http://uptime.example.com/
curl -I --resolve uptime.example.com:443:<node-ip> https://uptime.example.com/
curl -I --resolve grafana.example.com:443:<node-ip> https://grafana.example.com/
```

Первый запрос должен перенаправлять на HTTPS, второй — отвечать от Gatus, третий
без сессии — направлять на вход. Дополнительно проверьте вход в защищённый
сервис и доступ к исходному URL после авторизации.

## HTTP/2

HTTPS-слушатели должны отдавать HTTP/2:

```sh
openssl s_client -connect <node-ip>:443 -servername <сервис>.example.com \
  -alpn h2 -brief </dev/null 2>&1 | grep -i alpn
curl -sI --http2 --resolve <сервис>.example.com:443:<node-ip> \
  https://<сервис>.example.com/ | head -1
```

Первая команда должна вернуть `ALPN protocol: h2`, вторая — строку `HTTP/2`.
Если приходит `No ALPN negotiated` или `HTTP/1.1`, проверьте условие
`OverlappingTLSConfig` у Gateway: wildcard и apex должны использовать разные
сертификаты, иначе Envoy Gateway принудительно выбирает HTTP/1.1 из-за общего
SAN.

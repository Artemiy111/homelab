# Traefik

Активный обратный прокси этого репозитория. Маршрутизаторы используют
HTTPS-точку входа `websecure`, а `web` перенаправляет HTTP-запросы на HTTPS.
Порты 80 и 443 привязаны только к адресу узла и не пробрасываются на
интернет-роутере.

Маршруты приложений живут рядом с приложениями, а не здесь. `Gateway` и
`GatewayClass` тоже описаны отдельно от values чарта: hostname слушателя и
`certificateRef` требуют домена из этих values. В values Traefik выключены
`gateway.enabled` и `gatewayClass.enabled`, иначе чарт создал бы второй Gateway
без сертификата.

## TLS

TLS терминируется на entrypoint `websecure`. Сертификат отдаёт `Gateway`
`homelab` — `certificateRef` на секрет `wildcard-casa-tls` в namespace
`traefik`. TLSStore `default` (`tlsstore.yaml`) указывает на тот же секрет: он
нужен как fallback для SNI, которого нет среди сертификатов, и раньше ссылался
на секрет старого домена — такой запрос получал чужой сертификат.

## Backend protocols

TLS терминируется на Traefik; клиентский HTTP/2 и HTTP/3 не требуют, чтобы backend тоже умел этот протокол. По умолчанию второе плечо `Traefik -> Service` работает как HTTP/1.1.

Если конкретный backend умеет HTTP/2 cleartext, Service помечается `appProtocol: kubernetes.io/h2c` на нужном порту. `ServersTransport` для этого не используется: он управляет TLS к backend и `disableHTTP2`, но не переключает backend в `scheme: h2c`. End-to-end HTTP/3 до backend не включается.

## Вход через облако

Публичный вход `yc` заканчивается L4-форвардером (`apps/yc/casa-edge`), который
передаёт адрес клиента заголовком PROXY protocol. Такой трафик приходит на
отдельный entrypoint `edge`, а не на `websecure`: kube-proxy на узле маскирует
все обращения к `externalIPs` в адрес узла, поэтому на общем entrypoint
PROXY-заголовок пришлось бы требовать и от локальных клиентов, и от tailnet.

Доверие к заголовку ограничено адресом узла и tailnet. Адрес из заголовка
становится адресом клиента в access-логе, в метриках и для middleware, которые
ограничивают по IP; без него все запросы выглядят как один адрес узла.
Слушатели Gateway на `edge` повторяют `websecure`: маршруты приложений общие,
отличаются только порт и доверие к PROXY.

## Middleware

Общие middleware (forward auth `oauth2-proxy`, `secure-headers`,
`ratelimit-default`) объявлены в namespace `traefik`. `HTTPRoute` ссылается на них
через `ExtensionRef`, а он ищет `Middleware` **в namespace самого маршрута**:
`extensionRef` это `LocalObjectReference` без поля `namespace`. Поэтому в namespace
каждого потребителя лежит своя копия, а `allowCrossNamespace: true` на маршруты
`IngressRoute` больше не распространяется.

Заголовки, одинаковые для всех, на маршрутах не указываются: `secure-headers`
включён default'ом на `websecure` и `edge` и применяется к каждому маршруту
входа. Копии в namespace приложений остаются для того, что зависит от
приложения (forward auth, лимиты); у `secure-headers` они пока продублированы —
на результат это не влияет.

`X-Frame-Options` отдаётся со значением `SAMEORIGIN`, а не `DENY`: приложения
встраивают собственный интерфейс во фрейм того же origin — Element Call живёт
виджетом во фрейме Element Web. `SAMEORIGIN` закрывает для чужого origin то же
самое; разница только в запрете на собственный фрейм, а именно он приложению и
нужен. Браузеры считают `X-Frame-Options` устаревшим и предлагают вместо него
`Content-Security-Policy: frame-ancestors 'self'`, но глобально этот заголовок
через Traefik не поставить: `headers.contentSecurityPolicy` и
`customResponseHeaders` перезаписывают одноимённый заголовок приложения, и
собственный CSP (Vault, Grafana) был бы потерян.

Проверка значения — на любом хосте, где приложению нужен свой фрейм:

```sh
curl -sI https://element.example.com/widgets/element-call/index.html | grep -i x-frame-options
```

## Access-логи

JSON access-лог уходит в stdout, оттуда его забирает Alloy и отправляет в Loki.
Для облачного входа PROXY protocol предназначен для передачи адреса клиента;
фактическую доставку адреса проверяют по процедуре в `RUNBOOK.md`.

Заголовки в запись целиком не попадают: `User-Agent` включён поимённо,
остальные вырезаны. Query-строки вырезаются полностью — в них приходят токены и
параметры поиска, для разбора источника они не нужны.

## robots.txt по умолчанию

Все хосты получают один `/robots.txt` из общего пода nginx: поисковым системам
можно, AI-краулерам и SEO-ботам — нет. Точный путь приоритетнее `PathPrefix /`
приложения, поэтому новый сайт наследует политику, не добавляя файл в свой юнит.
Свой `/robots.txt` приложение отдать не сможет: маршрут перекроет его.

`robots.txt` — договорённость, а не защита: его соблюдают вежливые краулеры,
остальные игнорируют. Для них работает лимит соединений на публичном входе.

## Панель

После переключения клиентов на Technitium DNS панель доступна по адресу
`https://traefik.example.com/dashboard/`. Завершающий слеш обязателен.

Маршрут дашборда входит в манифесты юнита Traefik и доставляется через Argo.

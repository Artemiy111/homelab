# Argo CD

GitOps-контроллер кластера: источник правды — `main`, root-приложение
раскатывает `Application` из `clusters/casa/argocd/`. Параметры установки — в
`platform/casa/argocd/values.yaml`: это отклонения от дефолтов чарта, а не манифесты
кластера.

## Управление собой

Argo применяет свой чарт тем же способом, что и остальные юниты: спека
`clusters/casa/argocd/platform/argocd.yaml`, значения рядом с юнитом. Первичная
установка всё равно ручная — контроллер
не поставит себя в пустом кластере, — но дальше настройки живут в git: правка
`values.yaml`, коммит, синк. Дрейф настроек контроллера перестаёт быть невидимым,
а `helm upgrade` из бутстрапа становится одноразовым шагом (после адопции релиз
«забывают», иначе Helm и Argo начнут конкурировать).

Плата за это — самозамыкание: ошибка в юните отрежет доступ к GitOps. Поэтому у
приложения `Prune=false` (Argo ничего своего не удалит), а восстановление
описано в `RUNBOOK.md` и в `clusters/casa/argocd/bootstrap/README.md`: revert коммита и синк, а если
сломан сам контроллер — `helm install` с values из юнита.

Секрет `argocd-secret` исключён из сравнения (`ignoreDifferences` на `/data`):
`admin.password` и `server.secretkey` дописывает сам Argo в рантайме, в git их нет
по определению.

## Вход

Панель Argo обслуживается `HTTPRoute` и использует собственный вход Argo.
Активная конфигурация OIDC в отслеживаемых values не обнаружена. Внешняя
авторизация oauth2-proxy к панели не подключена; заголовки безопасности задаются
фильтром HTTPRoute.

## Как Argo применяет манифесты

Режим применения задаётся **по юниту**, в `spec.syncPolicy.syncOptions` его
спеки. Глобального тумблера у Argo нет: ни среди флагов
`argocd-application-controller`, ни в `argocd-cmd-params-cm`, ни в `AppProject`.
На отдельный ресурс режим задаётся аннотацией
`argocd.argoproj.io/sync-options: ServerSideApply=true`, но это тот же выбор,
только ниже уровнем. Так SSA стоит у всех юнитов, кроме юнитов с базами.

SSA применяет объект через `kubectl apply --server-side --force-conflicts`:
владение полями видно в `managedFields`, лимит аннотации
`last-applied-configuration` (262144 байта) не действует, а переход юнита с
client-side apply Argo доводит сам — миграцией менеджера полей
(`ClientSideApplyMigration`, включена по умолчанию). Поэтому `Force=true` для
перехвата владения не нужен: в Argo это другая опция (см. ниже).

**Исключение — юниты, владеющие CR с admission-дефолтами** (это `cnpg` с общим
кластером и четверо с выделенными базами: `immich`, `zitadel`, `dawarich`,
`uptime-kuma`). Они на client-side apply и с
`argocd.argoproj.io/compare-options: ServerSideDiff=false`. Оба оператора
дописывают значения в `spec` на admission (CNPG — `api/v1/cluster_defaults.go`,
`func (r *Cluster) Default()` и guard-вебхук; mariadb-operator — вебхук
`vmariadb-v1alpha1.kb.io`) и часть полей объявляют неизменяемыми
(`rootEmptyPassword`, `storage.ephemeral`). При SSA Argo забирает владение этими
полями себе и дальше считает их «своими, но в git не объявленными», то есть
пытается удалить на каждом sync: у CNPG вебхук возвращает их обратно (вечный
`OutOfSync`), у MariaDB неизменяемые отклоняют патч целиком (`SyncFailed`).
Классическое трёхстороннее сравнение по `last-applied-configuration` такие поля
поглощает, поэтому базам и нужен client-side apply. Если SSA для них понадобится,
условие — `ignoreDifferences` на каждое такое поле (у `Cluster` их около сорока)
плюс `RespectIgnoreDifferences`; `/spec/postgresql/parameters` целиком
игнорировать нельзя — там же лежат наши параметры, например `wal_keep_size`.

Расхождение по умолчанию считается server-side diff'ом —
`controller.diff.server.side: "true"` в `platform/casa/argocd/values.yaml`: Argo
делает dry-run применение и сравнивает результат с живым объектом, поэтому то,
что дописывают admission-вебхуки, расхождением не считается. Цена — dry-run на
каждое сравнение; юниту, которому он не подходит, сравнение возвращается
compare-опцией `ServerSideDiff=false` (так сделано у баз). Ограничение, о которое
легко споткнуться: server-side diff меняет способ **сравнения**, но не
**владение** полями — от удаления полей, которые Argo себе присвоил, он не
спасает.

Исключения из сравнения пишем JSON Pointer'ами (`jsonPointers`), а не
`jqPathExpressions`: указатели переносимы (тот же формат у `spec.ignore` во Flux
и у `kubectl`), и их достаточно везде, кроме wildcard'ов по массивам — там jq
неизбежен, но таких правил у нас нет: дефолты apiserver поглощает server-side
diff.

`Replace=true` и `Force=true` — не режимы применения, а `kubectl replace` и
`delete/create`, то есть пересоздание ресурса. Для `Cluster` и `MariaDB` это
означает потерю PVC, поэтому в юнитах баз они не используются.

Если в `argocd app diff` появились строки `<` на полях, которых нет в git, это
обычно след живого применения: `kubectl get -o yaml | kubectl apply -f -` кладёт
дефолты оператора в `last-applied-configuration`, и Argo пытается их удалить.
Неизменяемые поля при этом отбивает вебхук, и патч отклоняется целиком, так что
не доезжают даже аннотации. Лечится снятием аннотации у объекта, после чего
первый apply двусторонний (удалять ему нечего), а Argo перезаписывает аннотацию
своим рендером из git:

```sh
kubectl -n <ns> annotate <kind> <name> kubectl.kubernetes.io/last-applied-configuration-
```

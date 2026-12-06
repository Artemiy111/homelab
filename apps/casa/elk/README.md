# ELK

Стек логов Elasticsearch + Kibana + Filebeat. Заменён на Loki + Grafana Alloy
(`apps/casa/loki/`, `apps/casa/alloy/`): логи теперь идут в Loki и смотрятся в
Grafana. Стек отключён от кластера, но манифесты сохранены — к нему можно
вернуться ручным синком Application `elk`.

## Доставка в кластер

Юнит подключён к ArgoCD как обычный сервис (`clusters/casa/argocd/apps/elk.yaml`),
но Application заведён **без automated sync**: Argo не применяет манифесты
сам, стек не разворачивается от слияния в main. Полный синк Application —
осознанное включение стека.

Почему подов нет: Elasticsearch- и Kibana-`CR` в кластере отсутствуют, а
`Beat` filebeat остался без ассоциации: его `elasticsearchRef` указывает на
отсутствующий `elk`, статус ассоциации — `Pending`, и ECK не создаёт
DaemonSet, пока ассоциации нет. В namespace `logging` живы только сам
Namespace, две NetworkPolicy и этот `Beat`. Оператор ECK продолжает работать
в `elastic-system`.

Namespace `logging` — `privileged`: filebeat идёт hostNetwork от root и
читает `/var/log/containers` и `/var/log/pods` с хоста, что не проходит ни
`restricted`, ни `baseline`. ECK-поды Elasticsearch/Kibana при этом работают
под своими дефолтными non-root securityContext — уровень namespace вынужден
покрывать filebeat.

## Перед ручным синком всего Application

- Данные Elasticsearch не сохранились: PVC в `logging` нет, при синке ECK
  создаст новый том `local-path` на 20Gi и пустой кластер.
- Маршрута к Kibana в манифестах нет (прежний `IngressRoute` удалён вместе
  с выводом стека); `kibana.example.com` через gateway не откроется, пока
  не добавлен `HTTPRoute`. `ServersTransport` для Kibana лежит в
  `manifests/serverstransport.yaml`.
- Filebeat при синке встанет DaemonSet'ом на всех узлах и начнёт слать логи
  в новый Elasticsearch; ILM в манифестах ограничивает хранение 30 днями.

Синкать только `Namespace` из этого Application можно выборочно — так
выставлены PSS-лейблы `privileged` без разворачивания стека.

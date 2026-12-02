# Локальные схемы kubeconform

Схемы здесь имеют приоритет перед зеркалом CRDs-catalog и используются как локально, так и в CI. Список ограничен ресурсами, для которых зафиксированная версия каталога не соответствует установленному API.

`operator.victoriametrics.com/vmagent_v1beta1.json` основана на [схеме CRDs-catalog](https://github.com/datreeio/CRDs-catalog/blob/fd90051867733c60d32d16450556e9cd18459aef/operator.victoriametrics.com/vmagent_v1beta1.json) с двумя дополнениями для VictoriaMetrics Operator v0.75.0: `spec.enableServiceLinks` имеет тип boolean, а элементы `spec.extraEnvs` проверяются по [схеме Kubernetes EnvVar версии 1.36.3](https://github.com/yannh/kubernetes-json-schema/blob/master/v1.36.3-standalone-strict/pod-v1.json). Оба поля поддерживаются API оператора; это проверяется также его admission webhook.

При обновлении оператора следует сравнить схему с его API и обновить её либо удалить локальную копию, когда схема каталога станет полной. После изменения нужно проверить допустимый VMAgent, отказ на неизвестное поле и некорректный `valueFrom`.

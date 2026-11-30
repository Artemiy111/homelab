# Open Container Initiative и Kubernetes
Дата проверки: 2026-11-30

OCI — Open Container Initiative, проект, который определяет открытые спецификации для совместимости контейнерных инструментов. OCI не является ни реестром, ни контейнерным движком, ни Kubernetes. Для понимания пути от сборки до запуска полезно разделять три спецификации:

| Спецификация | Что определяет | Чего сама по себе не делает |
|---|---|---|
| [Image Spec](https://github.com/opencontainers/image-spec/blob/v1.1.1/spec.md) | Формат образа: manifest, конфигурацию, слои и необязательный index | Не собирает и не запускает контейнер |
| [Distribution Spec](https://github.com/opencontainers/distribution-spec/blob/v1.1.1/spec.md) | HTTP API для передачи и обнаружения содержимого в registry | Не определяет процесс сборки и не гарантирует доверие к содержимому |
| [Runtime Spec](https://github.com/opencontainers/runtime-spec/blob/v1.2.1/runtime.md) | Конфигурацию среды и жизненный цикл контейнера из runtime bundle | Не является API Kubernetes и не требует конкретного registry |

Ссылки выше закреплены за выпущенными версиями, чтобы описание можно было воспроизвести. Номера трёх спецификаций развиваются независимо; соответствие одной версии не означает поддержку всех возможностей другой. Для актуального состояния и изменений см. страницы релизов [Image](https://github.com/opencontainers/image-spec/releases), [Distribution](https://github.com/opencontainers/distribution-spec/releases) и [Runtime](https://github.com/opencontainers/runtime-spec/releases). Поддержку конкретной возможности нужно проверять в используемых версиях клиента и registry.

## Как устроен образ

Образ — неизменяемое содержимое и метаданные, из которых можно подготовить среду запуска; контейнер — конкретный экземпляр процесса в подготовленной среде. Упрощённая структура:

```text
repository:tag или repository@digest
                 │
                 ▼
       image index (необязателен)
          ├── manifest linux/amd64
          └── manifest linux/arm64
                    ├── config
                    └── layers: нижний → ... → верхний
```

[Image index](https://github.com/opencontainers/image-spec/blob/v1.1.1/image-index.md) содержит descriptors манифестов, в том числе с OS и архитектурой. Он позволяет одной ссылке представлять несколько платформ: клиент выбирает подходящий вариант. Index необязателен; ссылка может указывать сразу на один manifest. Digest index фиксирует весь index, но разные архитектуры всё равно выберут разные дочерние manifests.

[Image manifest](https://github.com/opencontainers/image-spec/blob/v1.1.1/manifest.md) содержит descriptor конфигурации и упорядоченный список descriptors слоёв. [Descriptor](https://github.com/opencontainers/image-spec/blob/v1.1.1/descriptor.md) описывает тип содержимого (`mediaType`), размер и digest его байтов. Config хранит, среди прочего, архитектуру, OS, параметры запуска по умолчанию и идентификаторы распакованных слоёв; это не тот же `config.json`, который используется для запуска runtime bundle. См. [Image Configuration](https://github.com/opencontainers/image-spec/blob/v1.1.1/config.md).

[Layer](https://github.com/opencontainers/image-spec/blob/v1.1.1/layer.md) — архив изменений файловой системы, а не обязательно полная копия файловой системы. Слои применяются по порядку; специальные записи whiteout обозначают удаление объектов из нижних слоёв. Поэтому удаление файла в более позднем слое не стирает его байты из предыдущего: секреты нельзя помещать в слои даже временно. Слои могут использоваться несколькими образами и повторно использоваться из кеша. Digest сжатого blob слоя и DiffID распакованного слоя описывают разные последовательности байтов и не обязаны совпадать ([config](https://github.com/opencontainers/image-spec/blob/v1.1.1/config.md)).

OCI также определяет [image layout](https://github.com/opencontainers/image-spec/blob/v1.1.1/image-layout.md) для хранения содержимого в файловой системе: `oci-layout`, `index.json` и каталог `blobs/`. Это формат размещения, а не обязательное внутреннее устройство каждого registry.

## Registry, теги и digest

Registry хранит и раздаёт manifests и blobs в именованных repositories. Например, `registry.example.com/team/app:1.2.3` содержит адрес registry, имя repository и тег. Registry и repository — разные уровни организации; примеры здесь не относятся к стенду. При получении клиент запрашивает manifest по тегу или digest, затем нужные blobs по digest; [Distribution Spec](https://github.com/opencontainers/distribution-spec/blob/v1.1.1/spec.md) описывает также загрузку и обнаружение содержимого. Доступность push, удаления и других возможностей зависит от реализации и её конфигурации.

Тег — удобный читаемый указатель на manifest или index. Registry может разрешать его переназначение, поэтому даже похожее на версию имя само по себе не гарантирует неизменности. Digest вида `sha256:…` вычисляется по конкретным байтам объекта: изменение байтов меняет его идентичность. Digest index, manifest, config и каждого слоя — разные digest разных объектов. Проверка digest позволяет обнаружить несовпадение полученных байтов с ожидаемыми, но сама по себе не доказывает, кто опубликовал образ и можно ли ему доверять ([Distribution Spec](https://github.com/opencontainers/distribution-spec/blob/v1.1.1/spec.md), [descriptor](https://github.com/opencontainers/image-spec/blob/v1.1.1/descriptor.md)).

В Kubernetes ссылка `registry.example.com/team/app@sha256:<digest>` закрепляет содержимое; digest должен быть полным и взятым из доверенного процесса публикации. Можно указать и тег, и digest: для извлечения используется digest. Закрепление помогает повторяемости и откату, но обновление безопасности потребует намеренно изменить digest в Git. Сохранение объекта в registry и доступность нужной платформы также необходимы для нового развёртывания ([Kubernetes: Images](https://kubernetes.io/docs/concepts/containers/images/)).

`imagePullPolicy: Always` при каждом запуске запрашивает pull, но runtime может использовать уже закешированные слои. `IfNotPresent` использует локальный образ, если он есть. Политика по умолчанию устанавливается при создании объекта и автоматически не меняется при последующем изменении тега; подвижный тег способен привести к разным версиям на узлах. Для production Kubernetes рекомендует избегать `latest` и использовать осмысленный тег и/или digest ([Kubernetes: Images](https://kubernetes.io/docs/concepts/containers/images/)).

## От Pod до процесса

Типичная цепочка на Linux с containerd и runc:

```text
Pod → kubelet → CRI → containerd → shim → runc → процесс контейнера
                       │
                       └── registry: manifest, config, layers
```

1. Kubelet общается с runtime через [CRI](https://kubernetes.io/docs/concepts/containers/cri/) — Kubernetes API для управления контейнерами и образами. CRI и OCI решают разные задачи: первый связывает kubelet с runtime, спецификации OCI описывают переносимое содержимое и среду запуска.
2. CRI-плагин containerd обрабатывает запросы kubelet, управляет sandbox Pod и использует containerd для получения образа и запуска контейнера. В описанном варианте сеть Pod настраивается через CNI ([архитектура CRI-плагина](https://containerd.io/docs/main/cri/architecture/)).
3. Containerd подготавливает файловую систему и конфигурацию, затем взаимодействует с shim; shim вызывает runc для операций с контейнером. Это пример реализации: могут использоваться другие runtime и платформенные механизмы ([containerd Runtime V2](https://containerd.io/docs/main/runtime-v2/)).
4. OCI runtime получает bundle с `config.json` и корневой файловой системой. Runtime Spec определяет операции и состояния жизненного цикла; конфигурация описывает процесс и ограничения среды ([Runtime Spec](https://github.com/opencontainers/runtime-spec/blob/v1.2.1/runtime.md), [bundle](https://github.com/opencontainers/runtime-spec/blob/v1.2.1/bundle.md)). На Linux runc использует механизмы ядра, включая namespaces и cgroups; контейнер разделяет ядро хоста, а не получает собственное ядро виртуальной машины ([модель угроз containerd](https://containerd.io/docs/main/security/threat_model/)).

Образ задаёт значения по умолчанию, но итоговая конфигурация запуска также зависит от Pod и runtime. Совместимость формата не делает произвольный образ безопасным и не заменяет ограничения привилегий Pod.

## Supply chain: что проверять помимо digest

Digest отвечает на вопрос «те ли это байты?», если ожидаемый digest получен из доверенного источника. Для вопроса «кто и при каких условиях создал этот образ?» нужны дополнительные свидетельства и политика их проверки:

- **Подпись** связывает утверждение с ключом или идентичностью подписанта. Проверяющий должен задать доверенные ключи либо ожидаемые identity и issuer, а не просто обнаружить наличие подписи. Пример механизма — [проверка Cosign](https://docs.sigstore.dev/cosign/verifying/verify/).
- **Provenance / attestation** описывает происхождение и процесс сборки; полезно проверять источник, builder и параметры в соответствии с политикой. Наличие документа не делает его содержание истинным без проверки подписи и доверия к производителю ([SLSA provenance](https://slsa.dev/spec/v1.2/provenance)).
- **SBOM** перечисляет компоненты и помогает анализировать зависимости и известные уязвимости. Его полнота и актуальность зависят от способа создания; сканирование не доказывает отсутствие уязвимостей ([CISA: SBOM](https://www.cisa.gov/sbom)).
- **Политика допуска** может проверять эти свидетельства до запуска workload; важно проверять именно тот digest, который развёртывается, и учитывать платформенные manifests.

OCI допускает упаковку не только образов, но и других [артефактов](https://github.com/opencontainers/image-spec/blob/v1.1.1/manifest.md). Поле `subject` позволяет связать manifest артефакта с другим manifest; Distribution Spec 1.1 определяет Referrers API для обнаружения таких связей. Это механизм хранения и обнаружения, а не проверка подписи. Реестр и клиент могут отличаться поддержкой API и fallback-механизма; конкретный формат хранения подписей зависит от инструмента ([Distribution Spec 1.1.1](https://github.com/opencontainers/distribution-spec/blob/v1.1.1/spec.md)).

Практический путь для GitOps: собрать образ в контролируемом CI, сохранить digest и связанные свидетельства, проверить подпись и provenance по установленной политике, обновить digest через ревью и сохранить образ в registry на срок, необходимый для отката. Перед внедрением проверки убедиться, что выбранные инструменты и registry поддерживают используемые форматы и платформы.

# Open WebUI

URL: `https://ai.example.com`

Чат-интерфейс для LLM. Сейчас **без движка инференса**: `ENABLE_OLLAMA_API` и
`ENABLE_OPENAI_API` выключены, чат не отвечает, пока бэкенд не добавлен. Первый
зарегистрированный пользователь становится администратором.

## Хранилище

Пользователи, чаты и настройки — в общем кластере CNPG `shared`, роль и база
`openwebui`. Подключение — `DATABASE_URL`, пароль из Secret `open-webui`. Схему
Open WebUI создаёт сам.

Состояния на поде нет: uploads, кэши и аудит в memory-backed `/tmp`. Модели
эмбеддингов качаются в `/tmp` (в образе read-only слой), поэтому после рестарта
скачиваются заново. Загрузки для RAG и изображения теряются — при появлении
движка их стоит вынести в S3 или том.

## Подключение движка

- LocalAI: `ENABLE_OPENAI_API=true`,
  `OPENAI_API_BASE_URL=http://local-ai.local-ai.svc.cluster.local/v1`,
  `OPENAI_API_KEY` из `kv/local-ai/secret`;
- свой Ollama: сервис с `OLLAMA_MODELS=/storage/media/ai/models`.

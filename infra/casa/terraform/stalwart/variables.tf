variable "domain" {
  description = "Корневой домен стенда, без схемы: адрес Stalwart собирается как mailserver.<домен>, почтовый домен и default_hostname — из него же"
  type        = string
}

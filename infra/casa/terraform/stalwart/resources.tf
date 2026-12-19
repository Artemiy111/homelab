resource "stalwart_http" "mail" {
  use_permissive_cors = true
}

resource "stalwart_domain" "mail" {
  name = local.domain
}

resource "stalwart_certificate" "mail" {
  certificate = {
    type      = "File"
    file_path = "/etc/stalwart-tls/tls.crt"
  }

  private_key = {
    type      = "File"
    file_path = "/etc/stalwart-tls/tls.key"
  }
}

resource "stalwart_metrics" "mail" {
  service_name      = "stalwart"
  service_namespace = "mailserver"

  prometheus = {
    type          = "Enabled"
    auth_username = "metrics"
    auth_secret = {
      type      = "File"
      file_path = "/var/run/secrets/stalwart-metrics/password"
    }
  }

  open_telemetry = {
    type     = "Http"
    url      = local.otel_endpoint
    interval = 60000
  }
}

resource "stalwart_tracer_otel_http" "otel" {
  url                  = local.otel_endpoint
  enable               = true
  enable_log_exporter  = false
  enable_span_exporter = true
  level                = "debug"
  events_policy        = "include"
  events               = local.otel_events
}

resource "stalwart_system_settings" "mail" {
  default_certificate_id = stalwart_certificate.mail.id
  default_domain_id      = stalwart_domain.mail.id
  default_hostname       = "mail.${local.domain}"
}

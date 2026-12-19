terraform {
  required_version = "~> 1.16"

  backend "s3" {
    bucket = "terraform-state"
    key    = "clusters/casa/stalwart/terraform.tfstate"
    region = "us-east-1"

    endpoints = {
      s3 = "https://s3.biplane.casa"
    }

    use_path_style              = true
    use_lockfile                = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
  }

  required_providers {
    stalwart = {
      source  = "tahacodes/stalwart"
      version = "~> 1.0"
    }
  }
}

provider "stalwart" {
  endpoint = "https://mailserver.${local.domain}"
}

locals {
  domain        = "biplane.casa"
  otel_endpoint = "http://otel-collector.monitoring.svc.cluster.local:4318"

  otel_events = [
    "smtp.connection-start",
    "smtp.connection-end",
    "smtp.ehlo",
    "smtp.error",
    "imap.connection-start",
    "imap.connection-end",
    "imap.noop",
    "http.connection-start",
    "http.connection-end",
    "http.error",
    "delivery.attempt-start",
    "delivery.attempt-end",
    "delivery.delivered",
    "delivery.connect-error",
  ]
}

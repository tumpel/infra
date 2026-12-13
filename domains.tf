locals {
  stage_prefix         = var.stage == "prod" ? "" : "${var.stage}."
  api_hostname         = "api.${local.stage_prefix}${var.zone_name}"
  app_hostname         = "app.${local.stage_prefix}${var.zone_name}"
  dashboard_hostname   = var.stage == "prod" ? var.zone_name : "${var.stage}.${var.zone_name}"
  issuer_hostname      = "id.${local.stage_prefix}${var.zone_name}"
  proof_model_hostname = "proof-model.${local.stage_prefix}${var.zone_name}"
}

data "cloudflare_zone" "this" {
  provider = cloudflare.bootstrap
  filter = {
    name    = var.zone_name
    account = { id = var.account_id }
  }
}

resource "cloudflare_workers_custom_domain" "api" {
  provider   = cloudflare.bootstrap
  account_id = var.account_id
  zone_id    = data.cloudflare_zone.this.id
  hostname   = local.api_hostname
  service    = "tumpel-control-plane-${var.stage}"
}

resource "cloudflare_workers_custom_domain" "app" {
  provider   = cloudflare.bootstrap
  account_id = var.account_id
  zone_id    = data.cloudflare_zone.this.id
  hostname   = local.app_hostname
  service    = "tumpel-dashboard-${var.stage}"
}

resource "cloudflare_workers_custom_domain" "dashboard" {
  provider   = cloudflare.bootstrap
  account_id = var.account_id
  zone_id    = data.cloudflare_zone.this.id
  hostname   = local.dashboard_hostname
  service    = "tumpel-dashboard-${var.stage}"
}

resource "cloudflare_workers_custom_domain" "issuer" {
  provider   = cloudflare.bootstrap
  account_id = var.account_id
  zone_id    = data.cloudflare_zone.this.id
  hostname   = local.issuer_hostname
  service    = "tumpel-control-plane-${var.stage}"

  lifecycle {
    prevent_destroy = true
  }
}

resource "cloudflare_workers_custom_domain" "proof_model" {
  count      = var.stage == "dev" ? 1 : 0
  provider   = cloudflare.bootstrap
  account_id = var.account_id
  zone_id    = data.cloudflare_zone.this.id
  hostname   = local.proof_model_hostname
  service    = "tumpel-infra-${var.stage}"
}

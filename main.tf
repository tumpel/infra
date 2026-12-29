locals {
  browser_paths = [
    "/device",
    "/v1/tenants",
    "/v1/device/approve",
    "/v1/device/deny",
    "/oauth/consent",
    "/github/app/setup",
    "/github/app/created",
    "/github/app/installed",
    "/invitations/accept",
    "/v1/invitations/accept",
  ]
}

data "cloudflare_zero_trust_organization" "this" {
  account_id = var.account_id
}

resource "cloudflare_d1_database" "tumpel" {
  account_id            = var.account_id
  name                  = "tumpel-${var.stage}"
  primary_location_hint = "weur"

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [name]
  }
}

resource "cloudflare_zero_trust_access_policy" "approvers" {
  account_id = var.account_id
  name       = "tumpel approvers ${var.stage}"
  decision   = "allow"
  include    = [for email in distinct([for email in var.approver_emails : lower(email)]) : { email = { email = email } }]
}

resource "cloudflare_zero_trust_access_application" "browser" {
  account_id                = var.account_id
  name                      = "tumpel browser pages ${var.stage}"
  type                      = "self_hosted"
  session_duration          = "720h"
  app_launcher_visible      = false
  allowed_idps              = [var.otp_idp_id]
  auto_redirect_to_identity = true
  destinations              = [for path in local.browser_paths : { type = "public", uri = "${local.api_hostname}${path}" }]
  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.approvers.id
      precedence = 1
    },
    {
      id         = cloudflare_zero_trust_access_policy.proof.id
      precedence = 2
    }
  ]
}

resource "cloudflare_r2_bucket" "sessions" {
  account_id = var.account_id
  name       = "tumpel-sessions-${var.stage}"
  location   = "weur"

  lifecycle {
    prevent_destroy = true
  }
}

resource "cloudflare_r2_bucket_lifecycle" "sessions" {
  count = var.stage == "dev" ? 1 : 0

  account_id  = var.account_id
  bucket_name = cloudflare_r2_bucket.sessions.name

  rules = [
    {
      id      = "Default Multipart Abort Rule"
      enabled = true
      conditions = {
        prefix = ""
      }
      abort_multipart_uploads_transition = {
        condition = {
          type    = "Age"
          max_age = 604800
        }
      }
    },
    {
      id      = "Delete old transcripts of the live tenant"
      enabled = true
      conditions = {
        prefix = "13648761-0cbe-413a-9edf-989c480ef4dd/transcripts/"
      }
      delete_objects_transition = {
        condition = {
          type    = "Age"
          max_age = 86400
        }
      }
    }
  ]
}

resource "cloudflare_r2_bucket" "releases" {
  account_id = var.account_id
  name       = "tumpel-releases-${var.stage}"
  location   = "weur"

  lifecycle {
    prevent_destroy = true
  }
}

resource "cloudflare_queue" "releases" {
  account_id = var.account_id
  queue_name = "tumpel-releases-${var.stage}"

  settings = {
    delivery_delay = 60
  }
}

resource "cloudflare_queue" "releases_dead_letter" {
  account_id = var.account_id
  queue_name = "${cloudflare_queue.releases.queue_name}-dlq"
}

resource "cloudflare_queue" "session_archive" {
  account_id = var.account_id
  queue_name = "tumpel-session-archive-${var.stage}"
}

resource "cloudflare_queue" "session_archive_dead_letter" {
  account_id = var.account_id
  queue_name = "${cloudflare_queue.session_archive.queue_name}-dlq"
}

resource "cloudflare_queue" "work" {
  account_id = var.account_id
  queue_name = "tumpel-work-${var.stage}"
}

resource "cloudflare_queue" "work_dead_letter" {
  account_id = var.account_id
  queue_name = "${cloudflare_queue.work.queue_name}-dlq"
}

resource "cloudflare_queue" "calls" {
  account_id = var.account_id
  queue_name = "tumpel-calls-${var.stage}"
}

resource "cloudflare_queue" "calls_dead_letter" {
  account_id = var.account_id
  queue_name = "${cloudflare_queue.calls.queue_name}-dlq"
}

resource "cloudflare_r2_bucket_event_notification" "current_release" {
  account_id  = var.account_id
  bucket_name = cloudflare_r2_bucket.releases.name
  queue_id    = cloudflare_queue.releases.queue_id

  rules = [{
    actions     = ["PutObject", "CopyObject", "CompleteMultipartUpload"]
    prefix      = "current.json"
    suffix      = "current.json"
    description = "Tells the control plane a release was published, so it sends every Online host ReleasePublished"
  }]
}

resource "cloudflare_queue" "tool_versions" {
  account_id = var.account_id
  queue_name = "tumpel-tool-versions-${var.stage}"
}

resource "cloudflare_queue" "tool_versions_dead_letter" {
  account_id = var.account_id
  queue_name = "${cloudflare_queue.tool_versions.queue_name}-dlq"
}

resource "cloudflare_r2_bucket_event_notification" "tool_versions" {
  account_id  = var.account_id
  bucket_name = cloudflare_r2_bucket.sessions.name
  queue_id    = cloudflare_queue.tool_versions.queue_id

  rules = [{
    actions = ["PutObject"]
    prefix  = "tool-versions/"
  }]
}

resource "cloudflare_r2_bucket_cors" "sessions" {
  account_id  = var.account_id
  bucket_name = cloudflare_r2_bucket.sessions.name

  rules = [{
    allowed = {
      methods = ["PUT"]
      origins = ["https://${local.app_hostname}", "https://${local.dashboard_hostname}"]
      headers = ["content-type", "x-amz-checksum-sha256"]
    }
  }]
}

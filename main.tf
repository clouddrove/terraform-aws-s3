##-----------------------------------------------------------------------------
## Labels module callled that will be used for naming and tags.
##-----------------------------------------------------------------------------
module "labels" {
  source      = "clouddrove/labels/aws"
  version     = "1.3.1"
  name        = var.name
  repository  = var.repository
  environment = var.environment
  managedby   = var.managedby
  label_order = var.label_order
  extra_tags  = var.tags
}

##-----------------------------------------------------------------------------
## Terraform resource to create S3 bucket with different combination type specific features.
##-----------------------------------------------------------------------------
#tfsec:ignore:aws-s3-enable-bucket-encryption
#tfsec:ignore:aws-s3-encryption-customer-key
#tfsec:ignore:aws-s3-enable-bucket-logging
#tfsec:ignore:aws-s3-enable-versioning
resource "aws_s3_bucket" "s3_default" {
  count = var.enabled == true ? 1 : 0

  bucket              = var.s3_name != null ? var.s3_name : module.labels.id
  bucket_prefix       = var.bucket_prefix
  force_destroy       = var.force_destroy
  object_lock_enabled = var.object_lock_enabled
  tags                = module.labels.tags
}

##-----------------------------------------------------------------------------
## Terraform resource which creates policy for S3 bucket on AWS.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_policy" "s3_default" {
  count  = var.enabled && var.bucket_policy ? 1 : 0
  bucket = join("", aws_s3_bucket.s3_default[*].id)
  policy = var.aws_iam_policy_document

  depends_on = [
    aws_s3_bucket.s3_default
  ]
}

resource "aws_s3_bucket_policy" "block-http" {
  count  = var.enabled && var.only_https_traffic ? 1 : 0
  bucket = aws_s3_bucket.s3_default[0].id

  policy = var.block_http_bucket_policy != null ? var.block_http_bucket_policy : jsonencode({
    Version = "2012-10-17"
    Id      = "Blockhttp"
    Statement = [
      {
        "Sid" : "AllowSSLRequestsOnly",
        "Effect" : "Deny",
        "Principal" : "*",
        "Action" : "s3:*",
        "Resource" : [
          aws_s3_bucket.s3_default[0].arn,
          "${aws_s3_bucket.s3_default[0].arn}/*",
        ],
        "Condition" : {
          "Bool" : {
            "aws:SecureTransport" : "false"
          }
        }
      },
    ]
  })
}
##-----------------------------------------------------------------------------
## Provides an S3 bucket accelerate configuration resource.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_accelerate_configuration" "example" {
  count                 = var.enabled && var.acceleration_status == true ? 1 : 0
  bucket                = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner = var.expected_bucket_owner
  status                = var.configuration_status
}

##-----------------------------------------------------------------------------
## Provides an S3 bucket request payment configuration resource.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_request_payment_configuration" "example" {
  count = var.enabled && var.request_payer != null ? 1 : 0

  bucket                = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner = var.expected_bucket_owner
  payer                 = lower(var.request_payer) == "requester" ? "Requester" : "BucketOwner"
}

##-----------------------------------------------------------------------------
## Provides a resource for controlling versioning on an S3 bucket.
## Deleting this resource will either suspend versioning on the associated S3 bucket or simply remove the resource from Terraform state if the associated S3 bucket is unversioned.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_versioning" "example" {
  count = var.enabled && var.versioning == true ? 1 : 0

  bucket                = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner = var.expected_bucket_owner
  mfa                   = var.mfa
  versioning_configuration {
    status     = var.versioning_status
    mfa_delete = var.mfa_delete
  }
}

##-----------------------------------------------------------------------------
## Provides an S3 bucket (server access) logging resource.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_logging" "example" {
  count                 = var.enabled && var.logging == true ? 1 : 0
  bucket                = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner = var.expected_bucket_owner

  target_bucket = var.target_bucket
  target_prefix = var.target_prefix

  dynamic "target_grant" {
    for_each = var.logging_target_grants

    content {
      permission = target_grant.value.permission

      grantee {
        type          = target_grant.value.grantee.type
        id            = try(target_grant.value.grantee.id, null)
        email_address = try(target_grant.value.grantee.email_address, null)
        uri           = try(target_grant.value.grantee.uri, null)
      }
    }
  }

  dynamic "target_object_key_format" {
    for_each = var.logging_target_object_key_format == null ? [] : [var.logging_target_object_key_format]

    content {
      dynamic "partitioned_prefix" {
        for_each = try(target_object_key_format.value.partition_date_source, null) == null ? [] : [1]

        content {
          partition_date_source = target_object_key_format.value.partition_date_source
        }
      }

      dynamic "simple_prefix" {
        for_each = try(target_object_key_format.value.use_simple_prefix, false) ? [1] : []
        content {}
      }
    }
  }
}

##-----------------------------------------------------------------------------
## Provides a S3 bucket server-side encryption configuration resource.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  count                 = var.enabled && var.enable_server_side_encryption == true ? 1 : 0
  bucket                = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner = var.expected_bucket_owner

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = var.enable_kms == true ? "aws:kms" : var.sse_algorithm
      kms_master_key_id = contains(["aws:kms", "aws:kms:dsse"], var.enable_kms ? "aws:kms" : var.sse_algorithm) && var.kms_master_key_arn != "" ? var.kms_master_key_arn : null
    }

    bucket_key_enabled       = var.bucket_key_enabled
    blocked_encryption_types = var.blocked_encryption_types
  }
}

##-----------------------------------------------------------------------------
## Provides an S3 bucket Object Lock configuration resource.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_object_lock_configuration" "example" {
  count = var.enabled && var.object_lock_enabled && var.object_lock_configuration != null ? 1 : 0

  bucket                = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner = var.expected_bucket_owner
  token                 = try(var.object_lock_configuration.token, null)

  rule {
    default_retention {
      mode  = var.object_lock_configuration.mode
      days  = try(var.object_lock_configuration.days, null)
      years = try(var.object_lock_configuration.years, null)
    }
  }
}

##-----------------------------------------------------------------------------
## Provides an S3 bucket CORS configuration resource.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_cors_configuration" "example" {
  count = var.enabled && var.cors_rule != null ? 1 : 0

  bucket                = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner = var.expected_bucket_owner

  dynamic "cors_rule" {
    for_each = var.cors_rule == null ? [] : var.cors_rule

    content {
      id              = try(cors_rule.value.id, null)
      allowed_headers = cors_rule.value.allowed_headers
      allowed_methods = cors_rule.value.allowed_methods
      allowed_origins = cors_rule.value.allowed_origins
      expose_headers  = cors_rule.value.expose_headers
      max_age_seconds = cors_rule.value.max_age_seconds
    }
  }
}

##-----------------------------------------------------------------------------
## Provides an S3 bucket website configuration resource.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_website_configuration" "this" {
  count = var.enabled && length(keys(var.website)) > 0 ? 1 : 0

  bucket                = aws_s3_bucket.s3_default[0].id
  expected_bucket_owner = var.expected_bucket_owner

  dynamic "index_document" {
    for_each = try([var.website["index_document"]], [])

    content {
      suffix = index_document.value
    }
  }

  dynamic "error_document" {
    for_each = try([var.website["error_document"]], [])

    content {
      key = error_document.value
    }
  }

  dynamic "redirect_all_requests_to" {
    for_each = try([var.website["redirect_all_requests_to"]], [])

    content {
      host_name = redirect_all_requests_to.value.host_name
      protocol  = try(redirect_all_requests_to.value.protocol, null)
    }
  }

  dynamic "routing_rule" {
    for_each = try(flatten([var.website["routing_rules"]]), [])

    content {
      dynamic "condition" {
        for_each = [try([routing_rule.value.condition], [])]

        content {
          http_error_code_returned_equals = try(routing_rule.value.condition["http_error_code_returned_equals"], null)
          key_prefix_equals               = try(routing_rule.value.condition["key_prefix_equals"], null)
        }
      }

      redirect {
        host_name               = try(routing_rule.value.redirect["host_name"], null)
        http_redirect_code      = try(routing_rule.value.redirect["http_redirect_code"], null)
        protocol                = try(routing_rule.value.redirect["protocol"], null)
        replace_key_prefix_with = try(routing_rule.value.redirect["replace_key_prefix_with"], null)
        replace_key_with        = try(routing_rule.value.redirect["replace_key_with"], null)
      }
    }
  }
}

locals {
  acl_grants = var.grants == null ? var.acl_grants : flatten(
    [
      for g in var.grants : [
        for p in g.permissions : {
          id         = g.id
          type       = g.type
          permission = p
          uri        = g.uri
        }
      ]
  ])
  has_acl_grants = try(length(local.acl_grants), 0) > 0
  create_bucket_acl = var.enabled && (
    local.has_acl_grants ||
    (var.acl != null && (var.acl != "private" || (var.control_object_ownership && var.object_ownership != "BucketOwnerEnforced")))
  )
}

##-----------------------------------------------------------------------------
## Provides an S3 bucket ACL resource.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_acl" "default" {
  count                 = local.create_bucket_acl ? 1 : 0
  bucket                = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner = var.expected_bucket_owner

  acl = local.has_acl_grants ? null : var.acl

  dynamic "access_control_policy" {
    for_each = local.has_acl_grants ? [1] : []

    content {
      dynamic "grant" {
        for_each = local.acl_grants

        content {
          grantee {
            id   = grant.value.id
            type = grant.value.type
            uri  = grant.value.uri
          }
          permission = grant.value.permission
        }
      }

      owner {
        id           = var.owner_id
        display_name = try(var.owner["display_name"], null)

      }
    }
  }

  depends_on = [aws_s3_bucket_ownership_controls.this]
}

##-----------------------------------------------------------------------------
## Provides an independent configuration resource for S3 bucket lifecycle configuration.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_lifecycle_configuration" "default" {
  count                                  = var.enabled && var.enable_lifecycle_configuration_rules == true ? 1 : 0
  bucket                                 = join("", aws_s3_bucket.s3_default[*].id)
  expected_bucket_owner                  = var.expected_bucket_owner
  transition_default_minimum_object_size = var.transition_default_minimum_object_size

  dynamic "rule" {
    for_each = var.lifecycle_configuration_rules

    content {
      id     = rule.value.id
      status = rule.value.enabled == true ? "Enabled" : "Disabled"

      # Filter is always required due to https://github.com/hashicorp/terraform-provider-aws/issues/23299

      # -- The `filter` block supports two types of syntaxes, with `and {}` & without `and`
      # -- With `and {}` is used when user passes more than 1 attribute inside `filter` block OR if `tags` attribute is being used.
      # -- Creating 3 dynamic block for `filter` to satisfy all 3 conditions -
      #
      # 1: required `filter` block for `aws_s3_bucket_lifecycle_configuration` resource
      # 2: with `and`
      # 3: without `and` + `tags` attribute

      # -- `filter` block is required for `aws_s3_bucket_lifecycle_configuration` resource
      dynamic "filter" {
        for_each = length([
          for v in try(flatten([rule.value.filter]), []) : v
          if length([
            for key, value in v : key
            if !contains(["tags", "tag"], key) && value != null
          ]) + length(try(v.tags, v.tag, {})) > 0
        ]) == 0 ? [true] : []
        content {}
      }

      # -- block without `and`
      dynamic "filter" {
        for_each = [
          for v in try(flatten([rule.value.filter]), []) : v
          if length([
            for key, value in v : key
            if !contains(["tags", "tag"], key) && value != null
          ]) + length(try(v.tags, v.tag, {})) == 1
        ]

        content {
          object_size_greater_than = try(filter.value.object_size_greater_than, null)
          object_size_less_than    = try(filter.value.object_size_less_than, null)
          prefix                   = try(filter.value.prefix, null)

          dynamic "tag" {
            for_each = try(filter.value.tags, filter.value.tag, [])

            content {
              key   = tag.key
              value = tag.value
            }
          }
        }
      }

      # -- block with `and`
      dynamic "filter" {
        for_each = [
          for v in try(flatten([rule.value.filter]), []) :
          v
          if(
            length([
              for key, value in v : key
              if !contains(["tags", "tag"], key) && value != null
            ]) + length(try(v.tags, v.tag, {})) > 1
          )
        ]

        content {
          and {
            object_size_greater_than = try(filter.value.object_size_greater_than, null)
            object_size_less_than    = try(filter.value.object_size_less_than, null)
            prefix                   = try(filter.value.prefix, null)
            tags                     = try(filter.value.tags, filter.value.tag, null)
          }
        }
      }

      dynamic "abort_incomplete_multipart_upload" {
        for_each = try(tonumber(rule.value.abort_incomplete_multipart_upload_days), null) != null ? [1] : []
        content {
          days_after_initiation = rule.value.abort_incomplete_multipart_upload_days
        }
      }

      dynamic "noncurrent_version_expiration" {
        for_each = rule.value.enable_noncurrent_version_expiration ? [1] : []

        content {
          newer_noncurrent_versions = rule.value.noncurrent_version_expiration_newer
          noncurrent_days           = rule.value.noncurrent_version_expiration_days
        }
      }

      dynamic "noncurrent_version_transition" {
        for_each = rule.value.enable_glacier_transition ? [1] : []

        content {
          newer_noncurrent_versions = rule.value.noncurrent_version_glacier_transition_newer
          noncurrent_days           = rule.value.noncurrent_version_glacier_transition_days
          storage_class             = rule.value.storage_class
        }
      }

      dynamic "noncurrent_version_transition" {
        for_each = rule.value.enable_deeparchive_transition ? [1] : []

        content {
          newer_noncurrent_versions = rule.value.noncurrent_version_deeparchive_transition_newer
          noncurrent_days           = rule.value.noncurrent_version_deeparchive_transition_days
          storage_class             = rule.value.storage_class
        }
      }

      dynamic "noncurrent_version_transition" {
        for_each = rule.value.enable_standard_ia_transition ? [1] : []

        content {
          newer_noncurrent_versions = rule.value.noncurrent_version_standard_ia_transition_newer
          noncurrent_days           = rule.value.noncurrent_version_standard_ia_transition_days
          storage_class             = rule.value.storage_class
        }
      }

      dynamic "transition" {
        for_each = rule.value.enable_glacier_transition ? [1] : []

        content {
          date          = rule.value.glacier_transition_date
          days          = rule.value.glacier_transition_days
          storage_class = rule.value.storage_class
        }
      }

      dynamic "transition" {
        for_each = rule.value.enable_deeparchive_transition ? [1] : []

        content {
          date          = rule.value.deeparchive_transition_date
          days          = rule.value.deeparchive_transition_days
          storage_class = rule.value.storage_class
        }
      }

      dynamic "transition" {
        for_each = rule.value.enable_standard_ia_transition ? [1] : []

        content {
          date          = rule.value.standard_ia_transition_date
          days          = rule.value.standard_transition_days
          storage_class = rule.value.storage_class
        }
      }

      dynamic "expiration" {
        for_each = rule.value.enable_current_object_expiration ? [1] : []

        content {
          days                         = rule.value.expiration_days
          date                         = try(expiration.value.date, null)
          expired_object_delete_marker = try(expiration.value.expired_object_delete_marker, null)
        }
      }
    }
  }

  depends_on = [
    # versioning must be set before lifecycle configuration
    aws_s3_bucket_versioning.example
  ]
}

##-----------------------------------------------------------------------------
## Provides an independent configuration resource for S3 bucket replication configuration.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_replication_configuration" "this" {
  count = var.enabled && length(keys(var.replication_configuration)) > 0 ? 1 : 0

  bucket = aws_s3_bucket.s3_default[0].id
  role   = var.replication_configuration["role"]

  dynamic "rule" {
    for_each = flatten(try([var.replication_configuration["rule"]], [var.replication_configuration["rules"]], []))

    content {
      id       = try(rule.value.id, null)
      priority = try(rule.value.priority, null)
      status   = try(tobool(rule.value.status) ? "Enabled" : "Disabled", title(lower(rule.value.status)), "Enabled")

      dynamic "delete_marker_replication" {
        for_each = flatten(try([rule.value.delete_marker_replication_status], [rule.value.delete_marker_replication], []))

        content {
          status = try(tobool(delete_marker_replication.value) ? "Enabled" : "Disabled", title(lower(delete_marker_replication.value)))
        }
      }

      # Amazon S3 does not support this argument according to:
      # https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_replication_configuration
      # More infor about what does Amazon S3 replicate?
      # https://docs.aws.amazon.com/AmazonS3/latest/userguide/replication-what-is-isnot-replicated.html
      dynamic "existing_object_replication" {
        for_each = flatten(try([rule.value.existing_object_replication_status], [rule.value.existing_object_replication], []))

        content {
          status = try(tobool(existing_object_replication.value) ? "Enabled" : "Disabled", title(lower(existing_object_replication.value)))
        }
      }

      dynamic "destination" {
        for_each = try(flatten([rule.value.destination]), [])

        content {
          bucket        = destination.value.bucket
          storage_class = try(destination.value.storage_class, null)
          account       = try(destination.value.account_id, destination.value.account, null)

          dynamic "access_control_translation" {
            for_each = try(flatten([destination.value.access_control_translation]), [])

            content {
              owner = title(lower(access_control_translation.value.owner))
            }
          }

          dynamic "encryption_configuration" {
            for_each = flatten([try(destination.value.encryption_configuration.replica_kms_key_id, destination.value.replica_kms_key_id, [])])

            content {
              replica_kms_key_id = encryption_configuration.value
            }
          }

          dynamic "replication_time" {
            for_each = try(flatten([destination.value.replication_time]), [])

            content {
              # Valid values: "Enabled" or "Disabled"
              status = try(tobool(replication_time.value.status) ? "Enabled" : "Disabled", title(lower(replication_time.value.status)), "Disabled")

              dynamic "time" {
                for_each = try(flatten([replication_time.value.minutes]), [])

                content {
                  minutes = replication_time.value.minutes
                }
              }
            }

          }

          dynamic "metrics" {
            for_each = try(flatten([destination.value.metrics]), [])

            content {
              # Valid values: "Enabled" or "Disabled"
              status = try(tobool(metrics.value.status) ? "Enabled" : "Disabled", title(lower(metrics.value.status)), "Disabled")

              dynamic "event_threshold" {
                for_each = try(flatten([metrics.value.minutes]), [])

                content {
                  minutes = metrics.value.minutes
                }
              }
            }
          }
        }
      }

      dynamic "source_selection_criteria" {
        for_each = try(flatten([rule.value.source_selection_criteria]), [])

        content {
          dynamic "replica_modifications" {
            for_each = flatten([try(source_selection_criteria.value.replica_modifications.enabled, source_selection_criteria.value.replica_modifications.status, [])])

            content {
              # Valid values: "Enabled" or "Disabled"
              status = try(tobool(replica_modifications.value) ? "Enabled" : "Disabled", title(lower(replica_modifications.value)), "Disabled")
            }
          }

          dynamic "sse_kms_encrypted_objects" {
            for_each = flatten([try(source_selection_criteria.value.sse_kms_encrypted_objects.enabled, source_selection_criteria.value.sse_kms_encrypted_objects.status, [])])

            content {
              # Valid values: "Enabled" or "Disabled"
              status = try(tobool(sse_kms_encrypted_objects.value) ? "Enabled" : "Disabled", title(lower(sse_kms_encrypted_objects.value)), "Disabled")
            }
          }
        }
      }

      # Prefer the nested filter configuration, but keep supporting the legacy
      # rule-level prefix argument for existing module callers. When neither
      # filter nor prefix is set, the fallback emits filter { prefix = null }.
      # Max 1 block - filter - without any key arguments or tags
      dynamic "filter" {
        for_each = [
          for v in try(flatten([rule.value.filter]), [{ prefix = try(rule.value.prefix, null) }]) : v
          if length(keys(v)) == 0
        ]

        content {
        }
      }

      # Max 1 block - filter - with one key argument or a single tag
      dynamic "filter" {
        for_each = [for v in try(flatten([rule.value.filter]), [{ prefix = try(rule.value.prefix, null) }]) : v if max(length(keys(v)), length(try(rule.value.filter.tags, rule.value.filter.tag, []))) == 1]

        content {
          prefix = try(filter.value.prefix, null)

          dynamic "tag" {
            for_each = try(filter.value.tags, filter.value.tag, [])

            content {
              key   = tag.key
              value = tag.value
            }
          }
        }
      }

      # Max 1 block - filter - with more than one key arguments or multiple tags
      dynamic "filter" {
        for_each = [for v in try(flatten([rule.value.filter]), [{ prefix = try(rule.value.prefix, null) }]) : v if max(length(keys(v)), length(try(rule.value.filter.tags, rule.value.filter.tag, []))) > 1]

        content {
          and {
            prefix = try(filter.value.prefix, null)
            tags   = try(filter.value.tags, filter.value.tag, null)
          }
        }
      }
    }
  }

  # Must have bucket versioning enabled first
  depends_on = [aws_s3_bucket_versioning.example]
}

##-----------------------------------------------------------------------------
## Manages S3 bucket-level Public Access Block configuration.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_public_access_block" "this" {
  count                   = var.enabled && var.attach_public_policy ? 1 : 0
  bucket                  = aws_s3_bucket.s3_default[0].id
  block_public_acls       = var.block_public_acls
  block_public_policy     = var.block_public_policy
  ignore_public_acls      = var.ignore_public_acls
  restrict_public_buckets = var.restrict_public_buckets
}

##-----------------------------------------------------------------------------
## Provides a resource to manage S3 Bucket Ownership Controls.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_ownership_controls" "this" {
  count = var.enabled && var.control_object_ownership ? 1 : 0

  bucket = aws_s3_bucket.s3_default[0].id

  rule {
    object_ownership = var.object_ownership
  }

  # This `depends_on` is to prevent "A conflicting conditional operation is currently in progress against this resource."
  depends_on = [
    aws_s3_bucket_policy.s3_default,
    aws_s3_bucket.s3_default
  ]
}

##-----------------------------------------------------------------------------
## Tiering automatically stores objects in three access tiers: one tier optimized for frequent access, a lower-cost tier optimized for infrequent access, and a very-low-cost tier optimized for rarely accessed data.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_intelligent_tiering_configuration" "this" {
  for_each = { for k, v in var.intelligent_tiering : k => v if var.enabled }

  name   = try(each.value.name, each.key)
  bucket = aws_s3_bucket.s3_default[0].id
  status = try(tobool(each.value.status) ? "Enabled" : "Disabled", title(lower(each.value.status)), null)

  # Max 1 block - filter
  dynamic "filter" {
    for_each = length(try(flatten([each.value.filter]), [])) == 0 ? [] : [true]

    content {
      prefix = try(each.value.filter.prefix, null)
      tags   = try(each.value.filter.tags, null)
    }
  }

  dynamic "tiering" {
    for_each = each.value.tiering

    content {
      access_tier = tiering.key
      days        = tiering.value.days
    }
  }
}

resource "aws_s3_bucket_metric" "this" {
  for_each = { for k, v in var.metric_configuration : k => v if var.enabled }

  name   = try(each.value.name, each.key)
  bucket = aws_s3_bucket.s3_default[0].id

  dynamic "filter" {
    for_each = length(try(flatten([each.value.filter]), [])) == 0 ? [] : [true]
    content {
      prefix = try(each.value.filter.prefix, null)
      tags   = try(each.value.filter.tags, null)
    }
  }
}

resource "aws_s3_bucket_inventory" "this" {
  for_each = { for k, v in var.inventory_configuration : k => v if var.enabled }

  name                     = try(each.value.name, each.key)
  bucket                   = aws_s3_bucket.s3_default[0].id
  included_object_versions = each.value.included_object_versions
  enabled                  = try(each.value.enabled, true)
  optional_fields          = try(each.value.optional_fields, null)

  destination {
    bucket {
      bucket_arn = try(each.value.destination.bucket_arn, aws_s3_bucket.s3_default[0].arn)
      format     = try(each.value.destination.format, null)
      account_id = try(each.value.destination.account_id, null)
      prefix     = try(each.value.destination.prefix, null)

      dynamic "encryption" {
        for_each = length(try(flatten([each.value.destination.encryption]), [])) == 0 ? [] : [true]

        content {

          dynamic "sse_kms" {
            for_each = each.value.destination.encryption.encryption_type == "sse_kms" ? [true] : []

            content {
              key_id = try(each.value.destination.encryption.kms_key_id, null)
            }
          }

          dynamic "sse_s3" {
            for_each = each.value.destination.encryption.encryption_type == "sse_s3" ? [true] : []

            content {
            }
          }
        }
      }
    }
  }

  schedule {
    frequency = each.value.frequency
  }

  dynamic "filter" {
    for_each = length(try(flatten([each.value.filter]), [])) == 0 ? [] : [true]

    content {
      prefix = try(each.value.filter.prefix, null)
    }
  }
}

resource "aws_s3_bucket_analytics_configuration" "default" {
  for_each = { for k, v in var.analytics_configuration : k => v if var.enabled }

  bucket = aws_s3_bucket.s3_default[0].id
  name   = each.key

  dynamic "filter" {
    for_each = length(try(flatten([each.value.filter]), [])) == 0 ? [] : [true]

    content {
      prefix = try(each.value.filter.prefix, null)
      tags   = try(each.value.filter.tags, null)
    }
  }

  dynamic "storage_class_analysis" {
    for_each = length(try(flatten([each.value.storage_class_analysis]), [])) == 0 ? [] : [true]

    content {

      data_export {
        output_schema_version = try(each.value.storage_class_analysis.output_schema_version, null)

        destination {

          s3_bucket_destination {
            bucket_arn        = try(each.value.storage_class_analysis.destination_bucket_arn, aws_s3_bucket.s3_default[0].arn)
            bucket_account_id = try(each.value.storage_class_analysis.destination_account_id, null)
            format            = try(each.value.storage_class_analysis.export_format, "CSV")
            prefix            = try(each.value.storage_class_analysis.export_prefix, null)
          }
        }
      }
    }
  }
}

##-----------------------------------------------------------------------------
## Manages the complete S3 event notification configuration for the bucket.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_notification" "this" {
  count = var.enabled && var.notification_configuration != null ? 1 : 0

  bucket      = aws_s3_bucket.s3_default[0].id
  eventbridge = try(var.notification_configuration.eventbridge, false)

  dynamic "lambda_function" {
    for_each = try(var.notification_configuration.lambda_functions, [])

    content {
      id                  = try(lambda_function.value.id, null)
      lambda_function_arn = lambda_function.value.lambda_function_arn
      events              = lambda_function.value.events
      filter_prefix       = try(lambda_function.value.filter_prefix, null)
      filter_suffix       = try(lambda_function.value.filter_suffix, null)
    }
  }

  dynamic "queue" {
    for_each = try(var.notification_configuration.queues, [])

    content {
      id            = try(queue.value.id, null)
      queue_arn     = queue.value.queue_arn
      events        = queue.value.events
      filter_prefix = try(queue.value.filter_prefix, null)
      filter_suffix = try(queue.value.filter_suffix, null)
    }
  }

  dynamic "topic" {
    for_each = try(var.notification_configuration.topics, [])

    content {
      id            = try(topic.value.id, null)
      topic_arn     = topic.value.topic_arn
      events        = topic.value.events
      filter_prefix = try(topic.value.filter_prefix, null)
      filter_suffix = try(topic.value.filter_suffix, null)
    }
  }
}

##-----------------------------------------------------------------------------
## Enables tag-based attribute access control for a general purpose bucket.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_abac" "this" {
  count = var.enabled && var.abac_status != null ? 1 : 0

  bucket                = aws_s3_bucket.s3_default[0].id
  expected_bucket_owner = var.expected_bucket_owner

  abac_status {
    status = var.abac_status
  }
}

##-----------------------------------------------------------------------------
## Creates S3 Metadata live inventory and journal tables.
##-----------------------------------------------------------------------------
resource "aws_s3_bucket_metadata_configuration" "this" {
  count = var.enabled && var.metadata_configuration != null ? 1 : 0

  bucket                = aws_s3_bucket.s3_default[0].id
  expected_bucket_owner = var.expected_bucket_owner

  metadata_configuration {
    inventory_table_configuration {
      configuration_state = var.metadata_configuration.inventory_table_configuration.configuration_state

      dynamic "encryption_configuration" {
        for_each = try(var.metadata_configuration.inventory_table_configuration.encryption_configuration, null) == null ? [] : [var.metadata_configuration.inventory_table_configuration.encryption_configuration]

        content {
          sse_algorithm = encryption_configuration.value.sse_algorithm
          kms_key_arn   = try(encryption_configuration.value.kms_key_arn, null)
        }
      }
    }

    journal_table_configuration {
      dynamic "encryption_configuration" {
        for_each = try(var.metadata_configuration.journal_table_configuration.encryption_configuration, null) == null ? [] : [var.metadata_configuration.journal_table_configuration.encryption_configuration]

        content {
          sse_algorithm = encryption_configuration.value.sse_algorithm
          kms_key_arn   = try(encryption_configuration.value.kms_key_arn, null)
        }
      }

      record_expiration {
        expiration = var.metadata_configuration.journal_table_configuration.record_expiration.expiration
        days       = try(var.metadata_configuration.journal_table_configuration.record_expiration.days, null)
      }
    }
  }
}

##-----------------------------------------------------------------------------
## VPC Endpoint resource for S3.
##-----------------------------------------------------------------------------
data "aws_vpc_endpoint_service" "s3" {
  for_each     = { for ep in var.vpc_endpoints : ep.endpoint_count => ep }
  service      = "s3"
  service_type = each.value.service_type
}

resource "aws_vpc_endpoint" "endpoints" {
  for_each = { for ep in var.vpc_endpoints : ep.endpoint_count => ep }

  vpc_id            = each.value.vpc_id
  service_name      = data.aws_vpc_endpoint_service.s3[each.key].service_name
  vpc_endpoint_type = each.value.service_type
  auto_accept       = lookup(each.value, "auto_accept", null)

  security_group_ids  = lookup(each.value, "service_type", "Interface") == "Interface" ? length(distinct(lookup(each.value, "security_group_ids", []))) > 0 ? lookup(each.value, "security_group_ids", []) : null : null
  subnet_ids          = lookup(each.value, "service_type", "Interface") == "Interface" ? distinct(concat(lookup(each.value, "subnet_ids", []))) : null
  route_table_ids     = lookup(each.value, "service_type", "Interface") == "Gateway" ? lookup(each.value, "route_table_ids", null) : null
  policy              = lookup(each.value, "policy", null)
  private_dns_enabled = lookup(each.value, "service_type", "Interface") == "Interface" ? try(each.value.private_dns_enabled, null) : null

  tags = merge(module.labels.tags,
    {
      "Name" = format("%s-%s-%s", module.labels.id, "ep", each.value.endpoint_count)
    }
  )

  timeouts {
    create = try(var.timeouts.create, "20m")
    update = try(var.timeouts.update, "20m")
    delete = try(var.timeouts.delete, "20m")
  }
}

##-----------------------------------------------------------------------------
## Data sources for AWS account, partition, and region details.
##-----------------------------------------------------------------------------
data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

##-----------------------------------------------------------------------------
## S3Files File System Policy configuration.
##-----------------------------------------------------------------------------
resource "aws_s3files_file_system_policy" "s3files" {
  count          = var.enabled && var.enable_s3files && var.enable_s3files_file_system_policy ? 1 : 0
  file_system_id = aws_s3files_file_system.this[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "s3files:ClientMount"
        Resource = "*"
      }
    ]
  })

  depends_on = [aws_s3files_file_system.this]
}

##-----------------------------------------------------------------------------
## IAM Role with full access for S3Files operations.
##-----------------------------------------------------------------------------
resource "aws_iam_role" "s3_full_access_role" {
  count = var.enabled && var.enable_s3files && var.enable_s3files_access_role ? 1 : 0
  name  = format("%s-%s", module.labels.id, "full-access-role")

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "AllowS3FilesAssumeRole"
      Effect = "Allow"
      Principal = {
        Service = [
          "elasticfilesystem.amazonaws.com",
          "ec2.amazonaws.com",
          "lambda.amazonaws.com",
          "ecs-tasks.amazonaws.com"
        ]
      }
      Action = "sts:AssumeRole"
      Condition = {
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.current.account_id
        }
        ArnLike = {
          "aws:SourceArn" = "arn:aws:s3files:${data.aws_region.current.id}:${data.aws_caller_identity.current.account_id}:file-system/*"
        }
      }
    }]
  })
}

##-----------------------------------------------------------------------------
## IAM Policy attachment for S3Files full access role.
##-----------------------------------------------------------------------------
resource "aws_iam_role_policy" "bucket_access" {
  count = var.enabled && var.enable_s3files && var.enable_s3files_access_role ? 1 : 0
  name  = format("%s-%s", module.labels.id, "full-access-policy")
  role  = aws_iam_role.s3_full_access_role[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3BucketPermissions"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:ListBucketVersions"
        ]
        Resource = aws_s3_bucket.s3_default[0].arn
        Condition = {
          StringEquals = {
            "aws:ResourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "S3ObjectPermissions"
        Effect = "Allow"
        Action = [
          "s3:AbortMultipartUpload",
          "s3:DeleteObject*",
          "s3:GetObject",
          "s3:GetObject*",
          "s3:List*",
          "s3:PutObject*"
        ]
        Resource = "${aws_s3_bucket.s3_default[0].arn}/*"
        Condition = {
          StringEquals = {
            "aws:ResourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "EventBridgeManage"
        Effect = "Allow"
        Action = [
          "events:DeleteRule",
          "events:DisableRule",
          "events:EnableRule",
          "events:PutRule",
          "events:PutTargets",
          "events:RemoveTargets"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "events:ManagedBy" = "elasticfilesystem.amazonaws.com"
          }
        }
      },
      {
        Sid    = "EventBridgeRead"
        Effect = "Allow"
        Action = [
          "events:DescribeRule",
          "events:ListRuleNamesByTarget",
          "events:ListRules",
          "events:ListTargetsByRule"
        ]
        Resource = "*"
      },
      {
        Sid    = "S3FilesAccess"
        Effect = "Allow"
        Action = [
          "s3files:*"
        ]
        Resource = "*"
      }
    ]
  })
}

locals {
  create_s3files_kms_policy = var.enable_s3files_kms_policy != null ? var.enable_s3files_kms_policy : var.kms_key_arn != null
}

resource "aws_iam_role_policy" "kms_access" {
  count = var.enabled && var.enable_s3files && var.enable_s3files_access_role && local.create_s3files_kms_policy ? 1 : 0
  name  = format("%s-%s", module.labels.id, "s3files-kms-access-policy")
  role  = aws_iam_role.s3_full_access_role[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "UseKmsKeyWithS3Files"
      Effect = "Allow"
      Action = [
        "kms:GenerateDataKey",
        "kms:Encrypt",
        "kms:Decrypt",
        "kms:ReEncryptFrom",
        "kms:ReEncryptTo"
      ]
      Resource = var.kms_key_arn
      Condition = {
        StringLike = {
          "kms:ViaService" = "s3.${data.aws_region.current.id}.amazonaws.com"
          "kms:EncryptionContext:aws:s3:arn" = [
            aws_s3_bucket.s3_default[0].arn,
            "${aws_s3_bucket.s3_default[0].arn}/*"
          ]
        }
      }
    }]
  })
}

##-----------------------------------------------------------------------------
## S3Files File System resource.
##-----------------------------------------------------------------------------
resource "aws_s3files_file_system" "this" {
  count = var.enabled && var.enable_s3files && var.enable_s3files_file_system ? 1 : 0

  bucket   = aws_s3_bucket.s3_default[0].arn
  role_arn = var.enable_s3files_access_role ? aws_iam_role.s3_full_access_role[0].arn : var.s3files_full_access_role_arn

  kms_key_id = try(var.kms_key_arn, null)
  prefix     = try(var.prefix, null)
  region     = try(var.region, data.aws_region.current)

  tags = module.labels.tags

  depends_on = [
    aws_s3_bucket.s3_default,
    aws_s3_bucket_versioning.example,
    aws_iam_role_policy.bucket_access,
    aws_iam_role_policy.kms_access
  ]
}

##-----------------------------------------------------------------------------
## S3Files Access Point configuration.
##-----------------------------------------------------------------------------
resource "aws_s3files_access_point" "this" {
  count          = var.enabled && var.enable_s3files && var.enable_s3files_access_point ? 1 : 0
  file_system_id = aws_s3files_file_system.this[0].id

  posix_user {
    uid            = var.posix_user.uid
    gid            = var.posix_user.gid
    secondary_gids = var.posix_user.secondary_gids
  }

  region = try(var.region, data.aws_region.current)

  dynamic "root_directory" {
    for_each = var.root_directory != null ? [var.root_directory] : []

    content {
      path = try(root_directory.value.path, "/")

      dynamic "creation_permissions" {
        for_each = root_directory.value.creation_permissions != null ? [root_directory.value.creation_permissions] : []

        content {
          owner_uid   = creation_permissions.value.owner_uid
          owner_gid   = creation_permissions.value.owner_gid
          permissions = creation_permissions.value.permissions
        }
      }
    }
  }

  tags = module.labels.tags

  depends_on = [aws_s3files_file_system.this]
}

##-----------------------------------------------------------------------------
## S3Files Mount Target configuration.
##-----------------------------------------------------------------------------
resource "aws_s3files_mount_target" "this" {
  for_each = var.enabled && var.enable_s3files && var.enable_s3files_mount_targets ? {
    for idx, subnet in var.subnet_id : idx => subnet
  } : {}

  file_system_id = aws_s3files_file_system.this[0].id
  subnet_id      = each.value

  ip_address_type = var.ip_address_type
  ipv4_address    = var.ipv4_address
  ipv6_address    = var.ipv6_address
  security_groups = length(var.security_groups) > 0 ? var.security_groups : null

  region = try(var.region, data.aws_region.current)

  timeouts {
    create = "10m"
    update = "10m"
    delete = "10m"
  }

  depends_on = [aws_s3files_file_system.this]
}

##-----------------------------------------------------------------------------
## S3Files Synchronization configuration.
##-----------------------------------------------------------------------------
resource "aws_s3files_synchronization_configuration" "this" {
  count          = var.enabled && var.enable_s3files && var.enable_s3files_sync_config ? 1 : 0
  file_system_id = aws_s3files_file_system.this[0].id

  region = try(var.region, data.aws_region.current)

  dynamic "import_data_rule" {
    for_each = var.import_data_rules

    content {
      prefix         = import_data_rule.value.prefix
      size_less_than = import_data_rule.value.size_less_than
      trigger        = import_data_rule.value.trigger
    }
  }

  dynamic "expiration_data_rule" {
    for_each = var.expiration_data_rule != null ? [var.expiration_data_rule] : []

    content {
      days_after_last_access = expiration_data_rule.value.days_after_last_access
    }
  }

  depends_on = [aws_s3files_file_system.this]
}

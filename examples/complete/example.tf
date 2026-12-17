##-----------------------------------------------------------------------------
## Provider block added, Use the Amazon Web Services (AWS) provider to interact with the many resources supported by AWS.
##-----------------------------------------------------------------------------
provider "aws" {
  region = "ca-central-1"
}

locals {
  environment        = "test"
  label_order        = ["name", "environment"]
  availability_zones = ["ca-central-1a", "ca-central-1b"]
}

data "aws_canonical_user_id" "current" {}
##-----------------------------------------------------------------------------
## Provides details about a specific S3 bucket.
##-----------------------------------------------------------------------------
module "logging_bucket" {
  source = "./../../"

  name                     = "logging-x13"
  environment              = local.environment
  label_order              = local.label_order
  s3_name                  = ""
  acl                      = "log-delivery-write"
  control_object_ownership = true
  object_ownership         = "BucketOwnerPreferred"
}

module "vpc" {
  source  = "clouddrove/vpc/aws"
  version = "2.0.5"

  name        = "app"
  environment = local.environment
  cidr_block  = "172.16.0.0/16"
}

#tfsec:ignore:aws-ec2-no-excessive-port-access
#tfsec:ignore:aws-ec2-no-public-ingress-acl
module "subnets" {
  source             = "clouddrove/subnet/aws"
  version            = "2.0.3"
  name               = "subnet"
  environment        = local.environment
  availability_zones = local.availability_zones
  vpc_id             = module.vpc.vpc_id
  cidr_block         = module.vpc.vpc_cidr_block
  type               = "private"
  igw_id             = module.vpc.igw_id
  ipv6_cidr_block    = module.vpc.ipv6_cidr_block
}

##-----------------------------------------------------------------------------
## Below resources will create KMS-KEY and its components.
##-----------------------------------------------------------------------------
module "kms_key" {
  source      = "clouddrove/kms/aws"
  version     = "1.3.4"
  name        = "kms"
  environment = local.environment
  label_order = local.label_order

  enabled                 = true
  description             = "KMS key for s3"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  alias                   = "alias/s3"
  policy                  = data.aws_iam_policy_document.default.json
}

##-----------------------------------------------------------------------------
## Generates an IAM policy document in JSON format for use with resources that expect policy documents such as aws_iam_policy.
##-----------------------------------------------------------------------------
data "aws_iam_policy_document" "default" {
  version = "2012-10-17"
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["*"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
}

##-----------------------------------------------------------------------------
## Security Group Module Call.
##-----------------------------------------------------------------------------
module "security_group" {
  source  = "clouddrove/security-group/aws"
  version = "2.0.2"

  name        = "s3files-sg"
  environment = local.environment
  label_order = local.label_order
  vpc_id      = module.vpc.vpc_id

  ## INGRESS Rules
  new_sg_ingress_rules_with_cidr_blocks = [{
    rule_count  = 1
    from_port   = 2049
    protocol    = "tcp"
    to_port     = 2049
    cidr_blocks = [module.vpc.vpc_cidr_block]
    description = "NFS from VPC"
    }
  ]

  ## EGRESS Rules
  new_sg_egress_rules_with_cidr_blocks = [{
    rule_count  = 1
    from_port   = 0
    protocol    = "-1"
    to_port     = 0
    cidr_blocks = [module.vpc.vpc_cidr_block]
    description = "Allow all outbound traffic."
    }
  ]
}

##-----------------------------------------------------------------------------
## Provides details about a specific S3 bucket.
##-----------------------------------------------------------------------------
module "s3_bucket" {
  source = "./../../"

  name        = "arcx-13"
  environment = local.environment
  label_order = local.label_order
  s3_name     = "sedfdrg"

  #acceleration and request payer enable or disable.
  acceleration_status = true

  request_payer       = "BucketOwner"
  object_lock_enabled = true
  # logging of s3 bucket to destination bucket.
  logging       = true
  target_bucket = module.logging_bucket.id
  target_prefix = "logs"
  logging_target_object_key_format = {
    partition_date_source = "EventTime"
  }

  #encrption on s3 with default encryption and kms encryption .
  enable_server_side_encryption = true
  enable_kms                    = true
  kms_master_key_arn            = module.kms_key.key_arn
  bucket_key_enabled            = true
  blocked_encryption_types      = ["SSE-C"]

  # Publish all supported S3 events to EventBridge. Direct Lambda, SQS, and SNS
  # destinations can also be declared in this object.
  notification_configuration = {
    eventbridge = true
  }

  #object locking of s3.
  object_lock_configuration = {
    mode  = "GOVERNANCE"
    days  = 366
    years = null
  }

  versioning    = true
  force_destroy = true
  vpc_endpoints = [
    {
      endpoint_count = 1
      vpc_id         = module.vpc.vpc_id
      service_type   = "Interface"
      subnet_ids     = module.subnets.private_subnet_id
    },
    {
      endpoint_count = 2
      vpc_id         = module.vpc.vpc_id
      service_type   = "Gateway"
    }
  ]

  intelligent_tiering = {
    general = {
      status = "Enabled"
      filter = {
        prefix = "/"
        tags = {
          Environment = "dev"
        }
      }
      tiering = {
        ARCHIVE_ACCESS = {
          days = 180
        }
      }
    },
    documents = {
      status = false
      filter = {
        prefix = "documents/"
      }
      tiering = {
        ARCHIVE_ACCESS = {
          days = 125
        }
        DEEP_ARCHIVE_ACCESS = {
          days = 200
        }
      }
    }
  }

  metric_configuration = [
    {
      name = "documents"
      filter = {
        prefix = "documents/"
        tags = {
          priority = "high"
        }
      }
    },
    {
      name = "other"
      filter = {
        tags = {
          production = "true"
        }
      }
    },
    {
      name = "all"
    }
  ]

  #cross replicaton of s3
  cors_rule = [{
    allowed_headers = ["*"],
    allowed_methods = ["PUT", "POST"],
    allowed_origins = ["https://s3-website-test.hashicorp.com"],
    expose_headers  = ["ETag"],
    max_age_seconds = 3000
  }]

  #acl grant permission
  control_object_ownership = true
  object_ownership         = "BucketOwnerPreferred"
  grants = [
    {
      id          = null
      type        = "Group"
      permissions = ["READ", "WRITE"]
      uri         = "http://acs.amazonaws.com/groups/s3/LogDelivery"
    },
  ]
  owner_id = data.aws_canonical_user_id.current.id

  #lifecycle rule for s3
  enable_lifecycle_configuration_rules = true
  lifecycle_configuration_rules = [
    {
      id                                             = "log"
      enabled                                        = true
      enable_glacier_transition                      = false
      enable_deeparchive_transition                  = false
      enable_standard_ia_transition                  = false
      enable_current_object_expiration               = true
      enable_noncurrent_version_expiration           = true
      abort_incomplete_multipart_upload_days         = null
      noncurrent_version_glacier_transition_days     = 0
      noncurrent_version_deeparchive_transition_days = 0
      noncurrent_version_expiration_days             = 30
      standard_transition_days                       = 0
      glacier_transition_days                        = 0
      deeparchive_transition_days                    = 0
      storage_class                                  = "GLACIER"
      expiration_days                                = 365
      filter = {
        prefix = "myfolder1/myfolder2/"
        tags   = { "temp" : "true" }
      }
    },
    {
      id                                             = "log1"
      enabled                                        = true
      enable_glacier_transition                      = false
      enable_deeparchive_transition                  = false
      enable_standard_ia_transition                  = false
      enable_current_object_expiration               = true
      enable_noncurrent_version_expiration           = true
      abort_incomplete_multipart_upload_days         = 1
      noncurrent_version_glacier_transition_days     = 0
      noncurrent_version_deeparchive_transition_days = 0
      storage_class                                  = "DEEP_ARCHIVE"
      noncurrent_version_expiration_days             = 30
      standard_transition_days                       = 0
      glacier_transition_days                        = 0
      deeparchive_transition_days                    = 0
      expiration_days                                = 365
      filter = {
        prefix = null
        tags   = {}
      }
    }
  ]

  #static website on s3
  website = {
    index_document = "index.html"
    error_document = "error.html"
    routing_rules = [{
      condition = {
        key_prefix_equals = "docs/"
      },
      redirect = {
        replace_key_prefix_with = "documents/"
      }
      }, {
      condition = {
        http_error_code_returned_equals = 404
        key_prefix_equals               = "archive/"
      },
      redirect = {
        host_name          = "archive.myhost.com"
        http_redirect_code = 301
        protocol           = "https"
        replace_key_with   = "not_found.html"
      }
    }]
  }
  # enabled s3 files system
  enable_s3files = true
  kms_key_arn    = module.kms_key.key_arn
  prefix         = "/"
  root_directory = {
    path = "/"

    creation_permissions = {
      owner_uid   = 1000
      owner_gid   = 1000
      permissions = "0755"
    }
  }

  posix_user = {
    gid            = 1000
    uid            = 1000
    secondary_gids = [1001, 1002]
  }

  subnet_id       = module.subnets.private_subnet_id
  security_groups = [module.security_group.security_group_id]

  import_data_rules = [{
    prefix         = "/"
    size_less_than = 524288000
    trigger        = "ON_FILE_ACCESS"
  }]

  expiration_data_rule = {
    days_after_last_access = 10
  }

}

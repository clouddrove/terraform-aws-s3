#Module      : LABEL
#Description : Terraform label module variables.
variable "name" {
  type        = string
  default     = ""
  description = "Name  (e.g. `app` or `cluster`)."
}

variable "repository" {
  type        = string
  default     = "https://github.com/clouddrove/terraform-aws-s3"
  description = "Terraform current module repo"
}

variable "environment" {
  type        = string
  default     = ""
  description = "Environment (e.g. `prod`, `dev`, `staging`)."
}

variable "label_order" {
  type        = list(any)
  default     = []
  description = "Label order, e.g. `name`,`application`."
}

variable "managedby" {
  type        = string
  default     = "hello@clouddrove.com"
  description = "ManagedBy, eg 'CloudDrove'."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags to apply to all resources managed by the module (merged with module.labels.tags via extra_tags)."
}

# Module      : S3 BUCKET
# Description : Terraform S3 Bucket module variables.
variable "enabled" {
  type        = bool
  default     = true
  description = "Conditionally create S3 bucket."
}

variable "versioning" {
  type        = bool
  default     = true
  description = "Enable Versioning of S3."
}

variable "acl" {
  type        = string
  default     = null
  description = "Canned ACL to apply to the S3 bucket."
}

variable "enable_server_side_encryption" {
  type        = bool
  default     = false
  description = "Enable server-side encryption by default."
}

variable "sse_algorithm" {
  type        = string
  default     = "AES256"
  description = "The server-side encryption algorithm to use. Valid values are AES256 and aws:kms."
}

variable "enable_kms" {
  type        = bool
  default     = false
  description = "Enable KMS encryption. If false, uses AES256."
}

variable "kms_master_key_arn" {
  type        = string
  default     = ""
  description = "The AWS KMS master key ID used for the SSE-KMS encryption. This can only be used when you set the value of sse_algorithm as aws:kms. The default aws/s3 AWS KMS master key is used if this element is absent while the sse_algorithm is aws:kms."
}

variable "enable_lifecycle_configuration_rules" {
  type        = bool
  default     = false
  description = "enable or disable lifecycle_configuration_rules"
}

variable "lifecycle_configuration_rules" {
  type = list(object({
    id      = string
    enabled = bool
    filter  = any

    enable_glacier_transition            = bool
    enable_deeparchive_transition        = bool
    enable_standard_ia_transition        = bool
    enable_current_object_expiration     = bool
    enable_noncurrent_version_expiration = bool

    abort_incomplete_multipart_upload_days         = number
    noncurrent_version_glacier_transition_days     = optional(number)
    noncurrent_version_deeparchive_transition_days = optional(number)
    noncurrent_version_expiration_days             = optional(number)

    noncurrent_version_glacier_transition_newer     = optional(number)
    noncurrent_version_deeparchive_transition_newer = optional(number)
    noncurrent_version_standard_ia_transition_newer = optional(number)

    storage_class = optional(string)

    glacier_transition_date     = optional(number)
    standard_ia_transition_date = optional(number)
    deeparchive_transition_date = optional(number)

    standard_transition_days    = optional(number)
    glacier_transition_days     = optional(number)
    deeparchive_transition_days = optional(number)
    expiration_days             = optional(number)
  }))
  default     = null
  description = "A list of lifecycle rules"
}

# Module      : S3 BUCKET POLICY
# Description : Terraform S3 Bucket Policy module variables.
variable "aws_iam_policy_document" {
  type        = string
  default     = ""
  sensitive   = true
  description = "The text of the policy. Although this is a bucket policy rather than an IAM policy, the aws_iam_policy_document data source may be used, so long as it specifies a principal. For more information about building AWS IAM policy documents with Terraform, see the AWS IAM Policy Document Guide. Note: Bucket policies are limited to 20 KB in size."
}

variable "bucket_policy" {
  type        = bool
  default     = false
  description = "Conditionally create S3 bucket policy."
}

variable "force_destroy" {
  type        = bool
  default     = false
  description = "A boolean that indicates all objects should be deleted from the bucket so that the bucket can be destroyed without error. These objects are not recoverable."
}

variable "bucket_prefix" {
  type        = string
  default     = null
  description = " (Optional, Forces new resource) Creates a unique bucket name beginning with the specified prefix."
}

variable "expected_bucket_owner" {
  type        = string
  default     = null
  description = "The account ID of the expected bucket owner"
}

variable "owner" {
  type        = map(string)
  default     = {}
  description = "Bucket owner's display name and ID. Conflicts with `acl`"
}

variable "grants" {
  type = list(object({
    id          = string
    type        = string
    permissions = list(string)
    uri         = string
  }))
  default     = null
  description = "ACL Policy grant.conflict with acl.set acl null to use this"
}

variable "acl_grants" {
  type = list(object({
    id         = string
    type       = string
    permission = string
    uri        = string
  }))
  default = null

  description = "A list of policy grants for the bucket. Conflicts with `acl`. Set `acl` to `null` to use this."
}

variable "owner_id" {
  type        = string
  default     = ""
  description = "The canonical user ID associated with the AWS account."
}

variable "logging" {
  type        = bool
  default     = false
  description = "Logging Object to enable and disable logging"
}

variable "target_bucket" {
  type        = string
  default     = ""
  description = "The bucket where you want Amazon S3 to store server access logs."
}

variable "target_prefix" {
  type        = string
  default     = ""
  description = "A prefix for all log object keys."
}

variable "acceleration_status" {
  type        = bool
  default     = false
  description = "Sets the accelerate configuration of an existing bucket. Can be Enabled or Suspended"
}

variable "request_payer" {
  type        = string
  default     = null
  description = "(Optional) Specifies who should bear the cost of Amazon S3 data transfer. Can be either BucketOwner or Requester. By default, the owner of the S3 bucket would incur the costs of any data transfer. See Requester Pays Buckets developer guide for more information."
}

variable "website" {
  type        = any # map(string)
  default     = {}
  description = "Map containing static web-site hosting or redirect configuration."
}

variable "object_lock_configuration" {
  type = object({
    mode  = string #Valid values are GOVERNANCE and COMPLIANCE.
    days  = number
    years = number
  })
  default     = null
  description = "With S3 Object Lock, you can store objects using a write-once-read-many (WORM) model. Object Lock can help prevent objects from being deleted or overwritten for a fixed amount of time or indefinitely."

}

variable "cors_rule" {
  type = list(object({
    allowed_headers = list(string)
    allowed_methods = list(string)
    allowed_origins = list(string)
    expose_headers  = list(string)
    max_age_seconds = number
  }))
  default     = null
  description = "CORS Configuration specification for this bucket"
}

variable "replication_configuration" {
  type        = any
  default     = {}
  description = "Map containing cross-region replication configuration."
}

variable "attach_public_policy" {
  type        = bool
  default     = true
  description = "Controls if a user defined public bucket policy will be attached (set to `false` to allow upstream to apply defaults to the bucket)"
}

variable "block_public_acls" {
  type        = bool
  default     = true
  description = "Whether Amazon S3 should block public ACLs for this bucket."
}

variable "block_public_policy" {
  type        = bool
  default     = true
  description = "Whether Amazon S3 should block public bucket policies for this bucket."
}

variable "ignore_public_acls" {
  description = "Whether Amazon S3 should ignore public ACLs for this bucket."
  type        = bool
  default     = true
}

variable "restrict_public_buckets" {
  description = "Whether Amazon S3 should restrict public bucket policies for this bucket."
  type        = bool
  default     = true
}

variable "control_object_ownership" {
  description = "Whether to manage S3 Bucket Ownership Controls on this bucket."
  type        = bool
  default     = false
}

variable "object_ownership" {
  description = "Object ownership. Valid values: BucketOwnerEnforced, BucketOwnerPreferred or ObjectWriter. 'BucketOwnerEnforced': ACLs are disabled, and the bucket owner automatically owns and has full control over every object in the bucket. 'BucketOwnerPreferred': Objects uploaded to the bucket change ownership to the bucket owner if the objects are uploaded with the bucket-owner-full-control canned ACL. 'ObjectWriter': The uploading account will own the object if the object is uploaded with the bucket-owner-full-control canned ACL."
  type        = string
  default     = "ObjectWriter"
}

variable "configuration_status" {
  type        = string
  default     = "Enabled"
  description = "Versioning state of the bucket. Valid values: Enabled, Suspended, or Disabled. Disabled should only be used when creating or importing resources that correspond to unversioned S3 buckets."
}

variable "versioning_status" {
  type        = string
  default     = "Enabled"
  description = "Required if versioning_configuration mfa_delete is enabled) Concatenation of the authentication device's serial number, a space, and the value that is displayed on your authentication device."
}

variable "object_lock_enabled" {
  type        = bool
  default     = false
  description = "Whether S3 bucket should have an Object Lock configuration enabled."
}

variable "analytics_configuration" {
  type        = any
  default     = {}
  description = "Map containing bucket analytics configuration."
}

variable "vpc_endpoints" {
  type        = any
  default     = []
  description = "List of VPC endpoint configurations to create for S3 access within a VPC."
}

variable "timeouts" {
  description = "Define maximum timeout for creating, updating, and deleting VPC endpoint resources"
  type        = map(string)
  default     = {}
}

variable "s3_name" {
  type        = string
  default     = null
  description = "name of s3 bucket"
}

variable "only_https_traffic" {
  type        = bool
  default     = true
  description = "This veriables use for only https traffic."
}

variable "block_http_bucket_policy" {
  type        = any
  default     = null
  description = "Custome bucket policy to block https traffic"
}

variable "mfa_delete" {
  type        = string
  default     = "Disabled"
  description = "Specifies whether MFA delete is enabled in the bucket versioning configuration. Valid values: Enabled or Disabled."
}

variable "intelligent_tiering" {
  type        = any
  default     = {}
  description = "Map containing intelligent tiering configuration."
}

variable "metric_configuration" {
  type        = any
  default     = []
  description = "Map containing bucket metric configuration."
}

variable "inventory_configuration" {
  type        = any
  default     = {}
  description = "Map containing S3 inventory configuration."
}

variable "mfa" {
  type        = string
  default     = null
  description = "Optional, Required if versioning_configuration mfa_delete is enabled) Concatenation of the authentication device's serial number, a space, and the value that is displayed on your authentication device."
}

variable "enable_s3files" {
  description = "Flag to enable S3Files resources (file system, access point, mount target, etc.)."
  type        = bool
  default     = false
}

variable "enable_s3files_access_role" {
  description = "Enable creation of IAM role for S3 Files access"
  type        = bool
  default     = false
}

variable "enable_s3files_file_system" {
  description = "Enable creation of S3Files file system"
  type        = bool
  default     = true
}

variable "enable_s3files_file_system_policy" {
  description = "Enable creation of S3Files file system policy"
  type        = bool
  default     = true
}

variable "enable_s3files_iam" {
  description = "Enable IAM role for full S3Files access"
  type        = bool
  default     = true
}

variable "s3files_full_access_role_arn" {
  description = "ARN of an existing IAM role to be used for S3Files full access. Used when enable_s3files_iam is disabled."
  type        = string
  default     = null
}

variable "enable_s3files_access_point" {
  description = "Enable S3Files access point"
  type        = bool
  default     = true
}

variable "enable_s3files_mount_targets" {
  description = "Enable S3Files mount targets"
  type        = bool
  default     = true
}

variable "enable_s3files_sync_config" {
  description = "Enable S3Files synchronization configuration"
  type        = bool
  default     = true
}

variable "enable_s3files_kms_policy" {
  description = "Whether to attach a KMS access policy to the module-managed S3 Files role. Defaults to checking whether kms_key_arn is set. Set this explicitly when the key ARN is unknown at plan time."
  type        = bool
  default     = null
}

variable "kms_key_arn" {
  description = "KMS Key ID or ARN used to encrypt the S3Files file system. If not provided, default AWS encryption is used."
  type        = string
  default     = null
}

variable "prefix" {
  description = "Prefix path inside the S3 bucket to be used by the S3Files file system."
  type        = string
  default     = "/"
}

variable "region" {
  description = "AWS region where S3Files resources will be created. If null, provider region will be used."
  type        = string
  default     = null
}

variable "posix_user" {
  description = "POSIX user configuration for S3Files access point, including UID, GID, and optional secondary group IDs."
  type = object({
    uid            = number
    gid            = number
    secondary_gids = optional(list(number), [])
  })
  default = {
    gid            = 1000
    uid            = 1000
    secondary_gids = [1001, 1002]
  }
}

variable "root_directory" {
  description = "Configuration for the root directory of the S3Files access point, including optional creation permissions."
  type = object({
    path = optional(string, "/")

    creation_permissions = optional(object({
      owner_uid   = number
      owner_gid   = number
      permissions = string
    }), null)
  })
  default = null
}

variable "subnet_id" {
  description = "List of subnet IDs where S3Files mount targets will be created."
  type        = list(string)
  default     = []
}

variable "ip_address_type" {
  description = "Type of IP address to assign to mount targets (IPv4, IPv6, or dualstack depending on AWS support)."
  type        = string
  default     = null
}

variable "ipv4_address" {
  description = "Optional static IPv4 address to assign to the mount target."
  type        = string
  default     = null
}

variable "ipv6_address" {
  description = "Optional static IPv6 address to assign to the mount target."
  type        = string
  default     = null
}

variable "security_groups" {
  description = "List of security group IDs to associate with S3Files mount targets."
  type        = list(string)
  default     = []
}

variable "import_data_rules" {
  description = "List of rules to control which data is imported into the S3Files file system."
  type = list(object({
    prefix         = string
    size_less_than = number
    trigger        = string
  }))

  default = [
    {
      prefix         = "/"
      size_less_than = 524288000
      trigger        = "ON_FILE_ACCESS"
    }
  ]
}

variable "expiration_data_rule" {
  description = "Configuration to automatically expire data based on last access time."
  type = object({
    days_after_last_access = number
  })

  default = {
    days_after_last_access = 10
  }
}
## Configuration examples

### Event notifications

The module can send S3 events to EventBridge, Lambda, SQS, and SNS. The destination policy or Lambda permission must allow S3 before AWS accepts the notification configuration.

```hcl
notification_configuration = {
  eventbridge = true

  lambda_functions = [{
    id                  = "images"
    lambda_function_arn = aws_lambda_function.processor.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "images/"
  }]

  queues = [{
    queue_arn = aws_sqs_queue.deletions.arn
    events    = ["s3:ObjectRemoved:*"]
  }]

  topics = [{
    topic_arn     = aws_sns_topic.logs.arn
    events        = ["s3:ObjectCreated:*"]
    filter_suffix = ".log"
  }]
}
```

Amazon S3 replaces the complete notification configuration in one API call. Use only one Terraform resource or module to manage direct Lambda, SQS, and SNS notifications for a bucket. EventBridge is useful when independent stacks need to subscribe to the same bucket.

### Encryption

Use standard SSE-KMS with an S3 Bucket Key to reduce KMS request costs:

```hcl
sse_algorithm            = "aws:kms"
kms_master_key_id        = aws_kms_key.objects.arn
bucket_key_enabled       = true
blocked_encryption_types = ["SSE-C"]
```

For workloads requiring two encryption layers, use DSSE-KMS:

```hcl
sse_algorithm     = "aws:kms:dsse"
kms_master_key_id = aws_kms_key.objects.arn
```

S3 Bucket Keys are not supported with DSSE-KMS. The legacy `enable_kms = true` input selects standard `aws:kms`; leave it false when selecting `aws:kms:dsse` directly.

### Server access logging

Partitioned keys make server access logs easier to query and organize:

```hcl
logging       = true
target_bucket = module.access_logs.id
target_prefix = "s3-access/"

logging_target_object_key_format = {
  partition_date_source = "EventTime"
}
```

Set `use_simple_prefix = true` when the simple key format is required. AWS recommends granting log delivery through the destination bucket policy; `logging_target_grants` is available for ACL-based integrations.

### Attribute-based access control

```hcl
abac_status = "Enabled"
tags = {
  Environment = "production"
  DataClass   = "confidential"
}
```

Review IAM, Organizations, and bucket policies that use tag condition keys before enabling ABAC. Enabling it changes how bucket tags participate in authorization.

### Lifecycle transition object-size default

New or modified lifecycle configurations normally prevent objects smaller than 128 KB from transitioning to any storage class. To retain the older storage-class-specific behavior for Glacier Flexible Retrieval and Deep Archive, set:

```hcl
transition_default_minimum_object_size = "varies_by_storage_class"
```

An `object_size_greater_than` or `object_size_less_than` lifecycle rule filter takes precedence over this bucket-wide default.

### S3 Metadata tables

```hcl
metadata_configuration = {
  inventory_table_configuration = {
    configuration_state = "ENABLED"
    encryption_configuration = {
      sse_algorithm = "aws:kms"
      kms_key_arn   = aws_kms_key.metadata.arn
    }
  }

  journal_table_configuration = {
    record_expiration = {
      expiration = "ENABLED"
      days       = 30
    }
  }
}
```

S3 Metadata creates AWS-managed S3 Tables containing a live inventory and change journal. It is available only in supported Regions and can incur table storage, request, and initial inventory backfill charges. The caller also needs the S3 Metadata, S3 Tables, and related KMS permissions described by AWS.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| abac\_status | Enable or disable attribute-based access control for the general purpose bucket. Valid values are Enabled and Disabled. | `string` | `null` | no |
| acceleration\_status | Sets the accelerate configuration of an existing bucket. Can be Enabled or Suspended | `bool` | `false` | no |
| acl | Canned ACL to apply to the S3 bucket. Non-private ACLs require `control_object_ownership = true` and `object_ownership` set to `BucketOwnerPreferred` or `ObjectWriter`. When `acl = "private"` is set without ownership controls enabled (or under `BucketOwnerEnforced`), the ACL resource is skipped. If both `acl` and `grants`/`acl_grants` are set, grants take precedence. | `string` | `null` | no |
| acl\_grants | A list of policy grants for the bucket. Conflicts with `acl`. Set `acl` to `null` to use this. Requires `control_object_ownership = true` and `object_ownership` set to `BucketOwnerPreferred` or `ObjectWriter`. | <pre>list(object({<br>    id         = string<br>    type       = string<br>    permission = string<br>    uri        = string<br>  }))</pre> | `null` | no |
| analytics\_configuration | Map containing bucket analytics configuration. | `any` | `{}` | no |
| attach\_public\_policy | Controls if a user defined public bucket policy will be attached (set to `false` to allow upstream to apply defaults to the bucket) | `bool` | `true` | no |
| aws\_iam\_policy\_document | The text of the policy. Although this is a bucket policy rather than an IAM policy, the aws\_iam\_policy\_document data source may be used, so long as it specifies a principal. For more information about building AWS IAM policy documents with Terraform, see the AWS IAM Policy Document Guide. Note: Bucket policies are limited to 20 KB in size. | `string` | `""` | no |
| block\_http\_bucket\_policy | Custome bucket policy to block https traffic | `any` | `null` | no |
| blocked\_encryption\_types | Encryption types to block for object uploads. Supported values are SSE-C or NONE. | `list(string)` | `null` | no |
| block\_public\_acls | Whether Amazon S3 should block public ACLs for this bucket. | `bool` | `true` | no |
| block\_public\_policy | Whether Amazon S3 should block public bucket policies for this bucket. | `bool` | `true` | no |
| bucket\_policy | Conditionally create S3 bucket policy. | `bool` | `false` | no |
| bucket\_prefix | (Optional, Forces new resource) Creates a unique bucket name beginning with the specified prefix. | `string` | `null` | no |
| bucket\_key\_enabled | Whether to use an S3 Bucket Key for SSE-KMS. Leave null to use the AWS default. | `bool` | `null` | no |
| configuration\_status | Versioning state of the bucket. Valid values: Enabled, Suspended, or Disabled. Disabled should only be used when creating or importing resources that correspond to unversioned S3 buckets. | `string` | `"Enabled"` | no |
| control\_object\_ownership | Whether to manage S3 Bucket Ownership Controls on this bucket. | `bool` | `false` | no |
| cors\_rule | CORS Configuration specification for this bucket | <pre>list(object({<br>    id              = optional(string)<br>    allowed_headers = list(string)<br>    allowed_methods = list(string)<br>    allowed_origins = list(string)<br>    expose_headers  = optional(list(string))<br>    max_age_seconds = optional(number)<br>  }))</pre> | `null` | no |
| enable\_kms | Enable KMS encryption. If false, uses AES256. | `bool` | `false` | no |
| enable\_lifecycle\_configuration\_rules | enable or disable lifecycle\_configuration\_rules | `bool` | `false` | no |
| enable\_s3files | Flag to enable S3Files resources (file system, access point, mount target, etc.). | `bool` | `false` | no |
| enable\_s3files\_access\_point | Enable S3Files access point | `bool` | `true` | no |
| enable\_s3files\_access\_role | Enable creation of IAM role for S3 Files access | `bool` | `false` | no |
| enable\_s3files\_file\_system | Enable creation of S3Files file system | `bool` | `true` | no |
| enable\_s3files\_file\_system\_policy | Enable creation of S3Files file system policy | `bool` | `true` | no |
| enable\_s3files\_iam | Enable IAM role for full S3Files access | `bool` | `true` | no |
| enable\_s3files\_kms\_policy | Whether to attach a KMS access policy to the module-managed S3 Files role. Defaults to checking whether kms\_key\_arn is set. Set this explicitly when the key ARN is unknown at plan time. | `bool` | `null` | no |
| enable\_s3files\_mount\_targets | Enable S3Files mount targets | `bool` | `true` | no |
| enable\_s3files\_sync\_config | Enable S3Files synchronization configuration | `bool` | `true` | no |
| enable\_server\_side\_encryption | Enable server-side encryption by default. | `bool` | `false` | no |
| enabled | Conditionally create S3 bucket. | `bool` | `true` | no |
| environment | Environment (e.g. `prod`, `dev`, `staging`). | `string` | `""` | no |
| expected\_bucket\_owner | The account ID of the expected bucket owner | `string` | `null` | no |
| expiration\_data\_rule | Configuration to automatically expire data based on last access time. | <pre>object({<br>    days_after_last_access = number<br>  })</pre> | <pre>{<br>  "days_after_last_access": 10<br>}</pre> | no |
| force\_destroy | A boolean that indicates all objects should be deleted from the bucket so that the bucket can be destroyed without error. These objects are not recoverable. | `bool` | `false` | no |
| grants | ACL Policy grant. Conflicts with `acl`; set `acl` to `null` to use this. Requires `control_object_ownership = true` and `object_ownership` set to `BucketOwnerPreferred` or `ObjectWriter`. | <pre>list(object({<br>    id          = string<br>    type        = string<br>    permissions = list(string)<br>    uri         = string<br>  }))</pre> | `null` | no |
| ignore\_public\_acls | Whether Amazon S3 should ignore public ACLs for this bucket. | `bool` | `true` | no |
| import\_data\_rules | List of rules to control which data is imported into the S3Files file system. | <pre>list(object({<br>    prefix         = string<br>    size_less_than = number<br>    trigger        = string<br>  }))</pre> | <pre>[<br>  {<br>    "prefix": "/",<br>    "size_less_than": 524288000,<br>    "trigger": "ON_FILE_ACCESS"<br>  }<br>]</pre> | no |
| intelligent\_tiering | Map containing intelligent tiering configuration. | `any` | `{}` | no |
| inventory\_configuration | Map containing S3 inventory configuration. | `any` | `{}` | no |
| ip\_address\_type | Type of IP address to assign to mount targets (IPv4, IPv6, or dualstack depending on AWS support). | `string` | `null` | no |
| ipv4\_address | Optional static IPv4 address to assign to the mount target. | `string` | `null` | no |
| ipv6\_address | Optional static IPv6 address to assign to the mount target. | `string` | `null` | no |
| kms\_key\_arn | KMS Key ID or ARN used to encrypt the S3Files file system. If not provided, default AWS encryption is used. | `string` | `null` | no |
| kms\_master\_key\_arn | The AWS KMS master key ID used for the SSE-KMS encryption. This can only be used when you set the value of sse\_algorithm as aws:kms. The default aws/s3 AWS KMS master key is used if this element is absent while the sse\_algorithm is aws:kms. | `string` | `""` | no |
| label\_order | Label order, e.g. `name`,`application`. | `list(any)` | `[]` | no |
| lifecycle\_configuration\_rules | A list of lifecycle rules | <pre>list(object({<br>    id      = string<br>    enabled = bool<br>    filter  = any<br><br>    enable_glacier_transition            = bool<br>    enable_deeparchive_transition        = bool<br>    enable_standard_ia_transition        = bool<br>    enable_current_object_expiration     = bool<br>    enable_noncurrent_version_expiration = bool<br><br>    abort_incomplete_multipart_upload_days         = number<br>    noncurrent_version_glacier_transition_days     = optional(number)<br>    noncurrent_version_deeparchive_transition_days = optional(number)<br>    noncurrent_version_standard_ia_transition_days = optional(number)<br>    noncurrent_version_expiration_days             = optional(number)<br>    noncurrent_version_expiration_newer            = optional(number)<br><br>    noncurrent_version_glacier_transition_newer     = optional(number)<br>    noncurrent_version_deeparchive_transition_newer = optional(number)<br>    noncurrent_version_standard_ia_transition_newer = optional(number)<br><br>    storage_class = optional(string)<br><br>    glacier_transition_date     = optional(number)<br>    standard_ia_transition_date = optional(number)<br>    deeparchive_transition_date = optional(number)<br><br>    standard_transition_days    = optional(number)<br>    glacier_transition_days     = optional(number)<br>    deeparchive_transition_days = optional(number)<br>    expiration_days             = optional(number)<br>  }))</pre> | `null` | no |
| logging | Logging Object to enable and disable logging | `bool` | `false` | no |
| logging\_target\_grants | Optional grants applied to the server access logging destination. Bucket policies are preferred by AWS. | <pre>list(object({<br>    permission = string<br>    grantee = object({<br>      type          = string<br>      id            = optional(string)<br>      email_address = optional(string)<br>      uri           = optional(string)<br>    })<br>  }))</pre> | `[]` | no |
| logging\_target\_object\_key\_format | Server access log object key format. Set partition\_date\_source to EventTime or DeliveryTime, or set use\_simple\_prefix to true. | <pre>object({<br>    partition_date_source = optional(string)<br>    use_simple_prefix     = optional(bool, false)<br>  })</pre> | `null` | no |
| managedby | ManagedBy, eg 'CloudDrove'. | `string` | `"hello@clouddrove.com"` | no |
| metadata\_configuration | Amazon S3 Metadata configuration for live inventory and journal tables. Creating these tables can incur S3 Tables and backfill charges. | `object(...)` | `null` | no |
| metric\_configuration | Map containing bucket metric configuration. | `any` | `[]` | no |
| mfa | Optional, Required if versioning\_configuration mfa\_delete is enabled) Concatenation of the authentication device's serial number, a space, and the value that is displayed on your authentication device. | `string` | `null` | no |
| mfa\_delete | Specifies whether MFA delete is enabled in the bucket versioning configuration. Valid values: Enabled or Disabled. | `string` | `"Disabled"` | no |
| name | Name  (e.g. `app` or `cluster`). | `string` | `""` | no |
| notification\_configuration | S3 event notification configuration for EventBridge, Lambda, SQS, and SNS. Amazon S3 allows only one notification configuration per bucket, so this resource manages and replaces the bucket's entire notification configuration. Ensure required `aws_lambda_permission`, `aws_sqs_queue_policy`, or `aws_sns_topic_policy` resources are created beforehand to avoid destination validation errors. | `object(...)` | `null` | no |
| object\_lock\_configuration | With S3 Object Lock, you can store objects using a write-once-read-many (WORM) model. Object Lock can help prevent objects from being deleted or overwritten for a fixed amount of time or indefinitely. | <pre>object({<br>    mode  = string<br>    days  = optional(number)<br>    years = optional(number)<br>    token = optional(string)<br>  })</pre> | `null` | no |
| object\_lock\_enabled | Whether S3 bucket should have an Object Lock configuration enabled. | `bool` | `false` | no |
| object\_ownership | Object ownership. Valid values: BucketOwnerEnforced, BucketOwnerPreferred or ObjectWriter. 'BucketOwnerEnforced': ACLs are disabled, and the bucket owner automatically owns and has full control over every object in the bucket. 'BucketOwnerPreferred': Objects uploaded to the bucket change ownership to the bucket owner if the objects are uploaded with the bucket-owner-full-control canned ACL. 'ObjectWriter': The uploading account will own the object if the object is uploaded with the bucket-owner-full-control canned ACL. | `string` | `"ObjectWriter"` | no |
| only\_https\_traffic | This veriables use for only https traffic. | `bool` | `true` | no |
| owner | Bucket owner's display name and ID. Conflicts with `acl` | `map(string)` | `{}` | no |
| owner\_id | The canonical user ID associated with the AWS account. | `string` | `""` | no |
| posix\_user | POSIX user configuration for S3Files access point, including UID, GID, and optional secondary group IDs. | <pre>object({<br>    uid            = number<br>    gid            = number<br>    secondary_gids = optional(list(number), [])<br>  })</pre> | <pre>{<br>  "gid": 1000,<br>  "secondary_gids": [<br>    1001,<br>    1002<br>  ],<br>  "uid": 1000<br>}</pre> | no |
| prefix | Prefix path inside the S3 bucket to be used by the S3Files file system. | `string` | `"/"` | no |
| region | AWS region where S3Files resources will be created. If null, provider region will be used. | `string` | `null` | no |
| replication\_configuration | Map containing cross-region replication configuration. Note: rule-level `prefix` is deprecated in favor of `filter.prefix` and must not be combined with `filter`. | `any` | `{}` | no |
| repository | Terraform current module repo | `string` | `"https://github.com/clouddrove/terraform-aws-s3"` | no |
| request\_payer | (Optional) Specifies who should bear the cost of Amazon S3 data transfer. Can be either BucketOwner or Requester. By default, the owner of the S3 bucket would incur the costs of any data transfer. See Requester Pays Buckets developer guide for more information. | `string` | `null` | no |
| restrict\_public\_buckets | Whether Amazon S3 should restrict public bucket policies for this bucket. | `bool` | `true` | no |
| root\_directory | Configuration for the root directory of the S3Files access point, including optional creation permissions. | <pre>object({<br>    path = optional(string, "/")<br><br>    creation_permissions = optional(object({<br>      owner_uid   = number<br>      owner_gid   = number<br>      permissions = string<br>    }), null)<br>  })</pre> | `null` | no |
| s3\_name | name of s3 bucket | `string` | `null` | no |
| s3files\_full\_access\_role\_arn | ARN of an existing IAM role to be used for S3Files full access. Used when enable\_s3files\_iam is disabled. | `string` | `null` | no |
| security\_groups | List of security group IDs to associate with S3Files mount targets. | `list(string)` | `[]` | no |
| sse\_algorithm | The server-side encryption algorithm to use. Valid values are AES256 and aws:kms. | `string` | `"AES256"` | no |
| subnet\_id | List of subnet IDs where S3Files mount targets will be created. | `list(string)` | `[]` | no |
| tags | Additional tags to apply to all resources managed by the module (merged with module.labels.tags via extra\_tags). | `map(string)` | `{}` | no |
| target\_bucket | The bucket where you want Amazon S3 to store server access logs. | `string` | `""` | no |
| target\_prefix | A prefix for all log object keys. | `string` | `""` | no |
| timeouts | Define maximum timeout for creating, updating, and deleting VPC endpoint resources | `map(string)` | `{}` | no |
| transition\_default\_minimum\_object\_size | Default minimum object size behavior for lifecycle transitions. Valid values are all\_storage\_classes\_128K and varies\_by\_storage\_class. | `string` | `null` | no |
| versioning | Enable Versioning of S3. | `bool` | `true` | no |
| versioning\_status | Required if versioning\_configuration mfa\_delete is enabled) Concatenation of the authentication device's serial number, a space, and the value that is displayed on your authentication device. | `string` | `"Enabled"` | no |
| vpc\_endpoints | List of VPC endpoint configurations to create for S3 access within a VPC. | `any` | `[]` | no |
| website | Map containing static web-site hosting or redirect configuration. | `any` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| arn | The ARN of the s3 bucket. |
| aws\_s3files\_access\_point\_arn | ARN of the access point |
| aws\_s3files\_access\_point\_id | Identifier of the access point |
| aws\_s3files\_access\_point\_name | Access point name |
| aws\_s3files\_access\_point\_owner\_id | AWS account ID of the owner |
| aws\_s3files\_access\_point\_status | Access point status |
| aws\_s3files\_access\_point\_tags\_all | All tags including inherited ones |
| aws\_s3files\_file\_system\_arn | ARN of the file system |
| aws\_s3files\_file\_system\_creation\_time | Creation time |
| aws\_s3files\_file\_system\_id | Identifier of the file system |
| aws\_s3files\_file\_system\_name | File system name |
| aws\_s3files\_file\_system\_owner\_id | AWS account ID of the owner |
| aws\_s3files\_file\_system\_status | File system status |
| aws\_s3files\_file\_system\_status\_message | Status message |
| aws\_s3files\_file\_system\_tags\_all | All tags including provider-inherited ones |
| aws\_s3files\_mount\_target\_ids | List of mount target IDs |
| aws\_s3files\_mount\_target\_network\_interface\_ids | List of network interface IDs |
| aws\_s3files\_mount\_target\_statuses | List of mount target statuses |
| aws\_s3files\_mount\_target\_vpc\_ids | List of VPC IDs |
| bucket\_domain\_name | The Domain of the s3 bucket. |
| bucket\_regional\_domain\_name | The bucket region-specific domain name. The bucket domain name including the region name, please refer here for format. Note: The AWS CloudFront allows specifying S3 region-specific endpoint when creating S3 origin, it will prevent redirect issues from CloudFront to S3 Origin URL. |
| id | The ID of the s3 bucket. |
| latest\_version\_number | Latest sync configuration version number |
| metadata\_configuration | The S3 Metadata configuration, including generated table names and ARNs, if configured. |
| notification\_configuration\_id | The ID of the managed S3 bucket notification configuration, if configured. |
| region | The AWS Region where the bucket is hosted. |
| s3\_bucket\_hosted\_zone\_id | The Route 53 Hosted Zone ID for this bucket's region. |
| s3\_bucket\_lifecycle\_configuration\_rules | The lifecycle rules of the bucket, if the bucket is configured with lifecycle rules. If not, this will be an empty string. |
| s3\_bucket\_policy | The policy of the bucket, if the bucket is configured with a policy. If not, this will be an empty string. |
| s3\_bucket\_website\_domain | The domain of the website endpoint, if the bucket is configured with a website. If not, this will be an empty string. This is used to create Route 53 alias records. |
| s3\_bucket\_website\_endpoint | The website endpoint, if the bucket is configured with a website. If not, this will be an empty string. |
| tags | A mapping of tags to assign to the resource. |
| vpc\_endpoint\_ids | Map of configured S3 VPC endpoint keys to endpoint IDs. |

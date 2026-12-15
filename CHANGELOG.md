# Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [3.0.0] - 2026-12-05

### Changed / Breaking

- **Minimum versions**: Raised minimum required Terraform version to `>= 1.10.0` and AWS provider version to `>= 6.40.0` (required for `aws_s3files_file_system` and Optional+Computed handling of `blocked_encryption_types`, `bucket_key_enabled`, and `kms_master_key_id`).
- **Bucket ACL & Ownership Controls**: `aws_s3_bucket_acl.default` is now created whenever `grants`/`acl_grants` is set or a non-private `acl` is set (and explicitly `depends_on` `aws_s3_bucket_ownership_controls.this`). When both `acl` and `grants`/`acl_grants` are set, grants take precedence (matching v2.x behavior). Plan-time validation requires `control_object_ownership = true` and `object_ownership != "BucketOwnerEnforced"` for `grants`, `acl_grants`, and non-private `acl` values. Setting `acl = "private"` without ownership controls enabled (or under `BucketOwnerEnforced`) skips creating `aws_s3_bucket_acl.default`.
  - **Upgrade steps**:
    - If your bucket uses `grants`, `acl_grants`, or a non-private `acl` (for example `acl = "log-delivery-write"`), set `control_object_ownership = true` and `object_ownership = "BucketOwnerPreferred"` (or `"ObjectWriter"`), or migrate to a bucket policy (recommended for S3 server access logging).
    - If you previously passed `acl = "private"` without `control_object_ownership = true` and do not need ACLs, you can remove `acl = "private"` (the ACL resource is automatically skipped when ownership controls are not managed).
- **Intelligent-Tiering, Metric, and Inventory configuration names**: Resource `name` attributes now default to `try(each.value.name, each.key)` instead of `module.labels.id`. Because `name` is `ForceNew` on `aws_s3_bucket_intelligent_tiering_configuration`, `aws_s3_bucket_metric`, and `aws_s3_bucket_inventory`, upgrading will destroy and recreate existing configurations (note: recreating an inventory configuration can skip a scheduled report).
  - **Upgrade steps**: To avoid replacement on upgrade, explicitly set `name = "<existing-module-labels-id>"` on each map entry before applying, or use `terraform state mv` / plan the replacement during a maintenance window.
- **Plan-time variable validations**: Added validations on `sse_algorithm`, `bucket_key_enabled`, `blocked_encryption_types`, `transition_default_minimum_object_size`, `request_payer`, `object_lock_configuration`, `acl`, `grants`, `acl_grants`, `replication_configuration` (rejects rules combining `filter` and legacy `prefix`), `abac_status`, `metadata_configuration`, and `logging_target_object_key_format`.

### Added

- S3 notifications for EventBridge, Lambda, SQS, and SNS.
- S3 Metadata inventory and journal table configuration.
- S3 general purpose bucket ABAC configuration.
- SSE-KMS dual-layer encryption, S3 Bucket Keys, and blocked encryption type controls.
- Partitioned/simple server access log key formats and logging destination grants.
- Lifecycle transition default minimum object-size behavior.
- Outputs for bucket region, notification configuration, metadata tables, and VPC endpoints.

### Fixed

- Requester Pays configuration was never created because a string input was compared with a boolean.
- Canned and grant-based bucket ACL configurations were not created correctly.
- Replication rules emitted multiple mutually exclusive filter blocks.
- Intelligent-Tiering, metric, and inventory configurations ignored their map keys and reused one name.
- Analytics incorrectly used the bucket policy JSON as the destination account ID fallback.
- Lifecycle noncurrent expiration used the expiration days value as the version-count value.
- Lifecycle filters with multiple non-tag predicates produced no filter, and noncurrent Standard-IA transitions reused the Glacier day setting.

## [2.0.0] - 2023-10-03
### :sparkles: New Features
- [`069e255`](https://github.com/clouddrove/terraform-aws-s3/commit/069e255397266deb3499d077cb54260a798082d1) - updated tfsec.yml file and bug:updated changelog.yml name *(PR [#37](https://github.com/clouddrove/terraform-aws-s3/pull/37) by [@vibhutigoyal](https://github.com/vibhutigoyal))*
- [`6f4b7eb`](https://github.com/clouddrove/terraform-aws-s3/commit/6f4b7ebd5f287190149c7f47ec6e7564e6ca6c41) - add deepsource & added assignees,reviewer in dependabot *(commit by [@Tanveer143s](https://github.com/Tanveer143s))*
- [`b142890`](https://github.com/clouddrove/terraform-aws-s3/commit/b1428908739c50cc223371740318356688e49a1f) - update workflows and readme.yaml and readme.yaml *(commit by [@theprashantyadav](https://github.com/theprashantyadav))*
- [`d6406d7`](https://github.com/clouddrove/terraform-aws-s3/commit/d6406d7a66f4fa7a85d06f111134bfe1a7492458) - add bucket_policy resource and mfa_delete Argument *(PR [#46](https://github.com/clouddrove/terraform-aws-s3/pull/46) by [@mamrajyadav](https://github.com/mamrajyadav))*

### :bug: Bug Fixes
- [`5f3016f`](https://github.com/clouddrove/terraform-aws-s3/commit/5f3016fdb46f6709a768f4e0d9eae37d00ca8644) - Standardize Comments *(commit by [@13archit](https://github.com/13archit))*
- [`7fd25eb`](https://github.com/clouddrove/terraform-aws-s3/commit/7fd25eb0c6f7b24a7cd76721828b37f02152a322) - Update Workflow tags *(commit by [@13archit](https://github.com/13archit))*


## [1.3.0] - 2023-01-18
### :bug: Bug Fixes
- [`a1241a5`](https://github.com/clouddrove/terraform-aws-s3/commit/a1241a5d29b9e4fb3cb5376547055630bf233da9) - change policy description
- [`0421e95`](https://github.com/clouddrove/terraform-aws-s3/commit/0421e95c4f6ace2252b70dc5895f4b646aa74e54) - update workflows

## [0.15.2] - 2022-06-27
### :bug: Bug Fixes
- [`b406895`](https://github.com/clouddrove/terraform-aws-s3/commit/b4068957f3a331715b02c4635cdb4919d42b66e1) - use terraform letast version

## [0.15.1] - 2022-06-27
### :sparkles: New Features
- [`fc3a90f`](https://github.com/clouddrove/terraform-aws-s3/commit/fc3a90ffac0cd70b2930da0b71fc5c4f0f66f034) - add labels
- [`f9ff857`](https://github.com/clouddrove/terraform-aws-s3/commit/f9ff857f84ffeba6d186c885e57c8940213597ef) - create replication s3
- [`3bc52cf`](https://github.com/clouddrove/terraform-aws-s3/commit/3bc52cfd9143caa535e652969867af8c624dbca3) - Add resource

### :bug: Bug Fixes
- [`2e5c9c5`](https://github.com/clouddrove/terraform-aws-s3/commit/2e5c9c53004b59ac6b3c005462dc035823a26ef3) - update version
- [`12ef59e`](https://github.com/clouddrove/terraform-aws-s3/commit/12ef59ef692a0bb7dc18a23c5169d366d5b24413) - update github action
- [`e593baa`](https://github.com/clouddrove/terraform-aws-s3/commit/e593baa61fa22c6d6335476215895f173f47c1ba) - update github action


## [0.12.2.1] - 2022-01-05

## [0.12.7.4] - 2021-09-08

## [0.12.8.1] - 2021-09-06

## [0.12.7.3] - 2021-09-06

## [0.12.7.2] - 2021-09-06
### :bug: Bug Fixes
- [`ba6d013`](https://github.com/clouddrove/terraform-aws-s3/commit/ba6d0137d4e8808f6f71e69fe3bad66f66f70f35) - Update main.tf
- [`2cadcf8`](https://github.com/clouddrove/terraform-aws-s3/commit/2cadcf8cac11e293ed1b014130bf26ffbdfdcb05) - replication string update

## [0.15.0] - 2021-07-14
### :bug: Bug Fixes
- [`a3915b8`](https://github.com/clouddrove/terraform-aws-s3/commit/a3915b808975fc16462e743fdd5d45464a89f519) - module updated as per new version 4.2.0

## [0.14.0] - 2021-01-21
### :bug: Bug Fixes
- [`974a7c9`](https://github.com/clouddrove/terraform-aws-s3/commit/974a7c9a3241012fd29f3c714a45bce04163ceab) - fix terratest
- [`a1c45af`](https://github.com/clouddrove/terraform-aws-s3/commit/a1c45af62b16e8fc9e9823a7ccc9b3910510aa2a) - update module tags
- [`9470e38`](https://github.com/clouddrove/terraform-aws-s3/commit/9470e38d2a7f79f95ab2496f4cd4036db89cc0c8) - update labels version
- [`12e97ef`](https://github.com/clouddrove/terraform-aws-s3/commit/12e97ef1612f6d22cf4c60d67d78c0160a2e7523) - review changes
- [`8cfc4ae`](https://github.com/clouddrove/terraform-aws-s3/commit/8cfc4ae3e5c9afd01f2d3b9af3f1ee0378b9cc84) - s3 improvements for bridgecrew
- [`a05401e`](https://github.com/clouddrove/terraform-aws-s3/commit/a05401e20b5bf6d8b89047f4b7ce7ed92660cb44) - s3 bucket improvements with terraform 0.15.0
- [`5bd2f94`](https://github.com/clouddrove/terraform-aws-s3/commit/5bd2f947b26f9b38453311ea5a84fc6bd9430f78) - improved s3 module

### :sparkles: New Features
- [`80231db`](https://github.com/clouddrove/terraform-aws-s3/commit/80231db1bed61d99371e49a326fb95091a862d70) - added cors example

## [0.13.0] - 2020-10-20
### :bug: Bug Fixes
- [`184237a`](https://github.com/clouddrove/terraform-aws-s3/commit/184237a8b05ab1a1432c4f1469e8c54de20c9dcf) - Upgrade to 0.14

## [0.12.8] - 2020-10-07
### :bug: Bug Fixes
- [`098c179`](https://github.com/clouddrove/terraform-aws-s3/commit/098c179d893a49308541b65a1bea9022aa6c4653) - update terratest pipeline
- [`055ddb2`](https://github.com/clouddrove/terraform-aws-s3/commit/055ddb207c46b8cf64ef826ef6213093bdf163ea) - update terraform module
- [`44454c9`](https://github.com/clouddrove/terraform-aws-s3/commit/44454c99ce04034969777d76de9351e9d0eba6d3) - Upgrade terraform versionn to 0.13.0

## [0.12.7] - 2020-08-11
### :bug: Bug Fixes
- [`bec2ddc`](https://github.com/clouddrove/terraform-aws-s3/commit/bec2ddc8a3ff4623b5de8903fa5ee99fa9692a5f) - upgrade terraform module to 0.13
- [`ca07154`](https://github.com/clouddrove/terraform-aws-s3/commit/ca07154350ff003e319cc75f13b208037494e11c) - add new variable


## [0.12.6] - 2020-04-28
### :bug: Bug Fixes
- [`c581855`](https://github.com/clouddrove/terraform-aws-s3/commit/c581855734cbc80047def868087ccde8b19e534a) - formet tf
- [`f1190a5`](https://github.com/clouddrove/terraform-aws-s3/commit/f1190a55cb148b8dbd289186db0b00c6f1007cf5) - remove region variable

## [0.12.5] - 2020-04-15
### :bug: Bug Fixes
- [`02f783a`](https://github.com/clouddrove/terraform-aws-s3/commit/02f783a48dc7eb561befc19663156112080e45e0) - enable encryption with EBS
- [`a3b8dd0`](https://github.com/clouddrove/terraform-aws-s3/commit/a3b8dd08504b9019d25dadeb24b3fc08faa11d8e) - update format

## [0.12.4] - 2020-03-30
### :bug: Bug Fixes
- [`bf4f5ed`](https://github.com/clouddrove/terraform-aws-s3/commit/bf4f5edfdd19b3231405c3283c457900869ffc94) - update

## [0.12.3] - 2019-10-29
### :bug: Bug Fixes
- [`dc10769`](https://github.com/clouddrove/terraform-aws-s3/commit/dc10769e72acb01def8fe9309cf3fa2ee6346ed1) - fix labels managedby variables

## [0.12.2] - 2019-10-29
### :bug: Bug Fixes
- [`c315d8b`](https://github.com/clouddrove/terraform-aws-s3/commit/c315d8b460086d1b63ac1b2479c94ade693d84ea) - github action

## [0.12.1] - 2019-09-05
### :bug: Bug Fixes
- [`8133ee5`](https://github.com/clouddrove/terraform-aws-s3/commit/8133ee5df632029b436d8282ab93dc383a2fb5e5) - update tag in exapmles
- [`29a9ccb`](https://github.com/clouddrove/terraform-aws-s3/commit/29a9ccb6b0e605bc873a300ce79364ec0f471770) - change output syntax

## [0.12.0] - 2019-08-10

## [0.11.0] - 2019-08-10


[0.11.0]: https://github.com/clouddrove/terraform-aws-s3/compare/0.11.0...master
[0.12.0]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.0...master
[0.12.1]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.1...master
[0.12.2]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.2...master
[0.12.3]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.3...master
[0.12.4]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.4...master
[0.12.5]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.5...master
[0.12.6]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.6...master
[0.12.7]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.7...master
[0.12.8]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.8...master
[0.13.0]: https://github.com/clouddrove/terraform-aws-s3/compare/0.13.0...master
[0.14.0]: https://github.com/clouddrove/terraform-aws-s3/compare/0.14.0...master
[0.15.0]: https://github.com/clouddrove/terraform-aws-s3/compare/0.15.0...master
[0.12.7.2]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.7.2...master
[0.12.7.3]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.7.3...master
[0.12.8.1]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.8.1...master
[0.12.7.4]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.7.4...master
[0.12.2.1]: https://github.com/clouddrove/terraform-aws-s3/compare/0.12.2.1...master
[0.15.1]: https://github.com/clouddrove/terraform-aws-s3/compare/0.15.1...master
[0.15.2]: https://github.com/clouddrove/terraform-aws-s3/compare/0.15.2...master
[1.3.0]: https://github.com/clouddrove/terraform-aws-s3/compare/1.3.0...master
[2.0.0]: https://github.com/clouddrove/terraform-aws-s3/compare/1.3.0...2.0.0

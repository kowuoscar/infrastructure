# TERRAFORM STATE BUCKET

resource "minio_s3_bucket" "klabs-state-bucket" {
  bucket         = "klabs-state-bucket"
  acl            = "private"
  object_locking = false
}

resource "minio_s3_bucket_versioning" "klabs-state-bucket" {
  bucket = minio_s3_bucket.klabs-state-bucket.bucket

  versioning_configuration {
    status = "Enabled"
  }
}

resource "minio_s3_bucket_policy" "policy" {
  bucket = minio_s3_bucket.klabs-state-bucket.bucket

  policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "CiReadWrite",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : "arn:aws:iam:::user/p${var.hcloud-credentials-project}:${var.s3-rw-access-key}"
        },
        "Action" : [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:PutObject",
          "s3:DeleteObject"
        ],
        "Resource" : [
          "arn:aws:s3:::klabs-state-bucket",
          "arn:aws:s3:::klabs-state-bucket/*"
        ]
      },
      {
        "Sid" : "LocalReadOnly",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : "arn:aws:iam:::user/p${var.hcloud-credentials-project}:${var.s3-ro-access-key}"
        },
        "Action" : [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:GetObjectVersion"
        ],
        "Resource" : [
          "arn:aws:s3:::klabs-state-bucket",
          "arn:aws:s3:::klabs-state-bucket/*"
        ]
      }
    ]
  })
}

# ETCD SNAPSHOT BUCKET

resource "minio_s3_bucket" "klabs-snapshot-bucket" {
  bucket         = "klabs-snapshot-bucket"
  acl            = "private"
  object_locking = true
}

resource "minio_s3_bucket_versioning" "klabs-snapshot-bucket" {
  bucket = minio_s3_bucket.klabs-snapshot-bucket.bucket

  versioning_configuration {
    status = "Enabled"
  }
}

resource "minio_s3_bucket_object_lock_configuration" "klabs-snapshot-retention" {
  bucket              = minio_s3_bucket.klabs-snapshot-bucket.bucket
  object_lock_enabled = "Enabled"

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }
}

resource "minio_s3_bucket_lifecycle" "klabs-snapshot-bucket" {
  bucket = minio_s3_bucket.klabs-snapshot-bucket.bucket

  rule {
    id     = "delete-snapshot-after-30-days"
    status = "Enabled"

    expiration {
      days = 29
    }

    noncurrent_version_expiration {
      noncurrent_days = 1
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}


resource "minio_s3_bucket_policy" "snapshot-policy" {
  bucket = minio_s3_bucket.klabs-snapshot-bucket.bucket

  policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "AllowWriteOnlyUploadWithBucketOwnerControl",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : "arn:aws:iam:::user/p${var.hcloud-credentials-project}:${var.s3-snapshot-wo-access-key}"
        },
        "Action" : [
          "s3:PutObject"
        ],
        "Resource" : "arn:aws:s3:::klabs-snapshot-bucket/*",
        "Condition" : {
          "StringEquals" : {
            "s3:x-amz-acl" : "bucket-owner-full-control"
          }
        }
      },
      {
        # Explicit list on purpose: Hetzner ignores NotAction (tested 4 Dec 2026, PRD-33).
        "Sid" : "DenyReadDeleteAclAndLockToWriteOnly",
        "Effect" : "Deny",
        "Principal" : {
          "AWS" : "arn:aws:iam:::user/p${var.hcloud-credentials-project}:${var.s3-snapshot-wo-access-key}"
        },
        "Action" : [
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:GetObjectAcl",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectRetention",
          "s3:GetObjectLegalHold",
          "s3:DeleteObject",
          "s3:DeleteObjectVersion",
          "s3:ListBucket",
          "s3:ListBucketVersions",
          "s3:GetBucketAcl",
          "s3:PutBucketAcl",
          "s3:PutObjectAcl",
          "s3:PutObjectVersionAcl",
          "s3:PutObjectLegalHold",
          "s3:PutObjectRetention"
        ],
        "Resource" : [
          "arn:aws:s3:::klabs-snapshot-bucket",
          "arn:aws:s3:::klabs-snapshot-bucket/*"
        ]
      },
      {
        "Sid" : "DenyPutObjectWithOtherAclToWriteOnly",
        "Effect" : "Deny",
        "Principal" : {
          "AWS" : "arn:aws:iam:::user/p${var.hcloud-credentials-project}:${var.s3-snapshot-wo-access-key}"
        },
        "Action" : [
          "s3:PutObject"
        ],
        "Resource" : "arn:aws:s3:::klabs-snapshot-bucket/*",
        "Condition" : {
          "StringNotEquals" : {
            "s3:x-amz-acl" : "bucket-owner-full-control"
          }
        }
      },
      {
        "Sid" : "SnapshotReadOnly",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : "arn:aws:iam:::user/p${var.hcloud-credentials-project}:${var.s3-snapshot-ro-access-key}"
        },
        "Action" : [
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:ListBucket",
          "s3:GetBucketObjectLockConfiguration",
          "s3:GetLifecycleConfiguration"
        ],
        "Resource" : [
          "arn:aws:s3:::klabs-snapshot-bucket",
          "arn:aws:s3:::klabs-snapshot-bucket/*"
        ]
      }
    ]
  })
}

terraform {
  required_providers {
    minio = {
      source  = "aminueza/minio"
      version = "3.48.1"
    }
  }

  backend "s3" {
    bucket = "klabs-state-bucket"
    key    = "bootstrap/terraform.tfstate"
    region = "fsn1"
    endpoints = {
      s3 = "https://fsn1.your-objectstorage.com"
    }

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    use_path_style              = true
  }
}

provider "minio" {
  minio_server   = "fsn1.your-objectstorage.com"
  minio_user     = var.access_key
  minio_password = var.secret_key
  minio_region   = "fsn1"
  minio_ssl      = true
}
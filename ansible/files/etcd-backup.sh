#!/usr/bin/env bash
# Takes an etcd snapshot and uploads it to the backup bucket (ADR 0008).
# Run by etcd-backup.service; S3_* come from /etc/etcd-backup/s3.env.
set -euo pipefail

: "${S3_ENDPOINT:?}" "${S3_REGION:?}" "${S3_BUCKET:?}" "${S3_ACCESS_KEY:?}" "${S3_SECRET_KEY:?}"

pki=/etc/kubernetes/pki/etcd
timestamp=$(date -u +%Y%m%dT%H%M%SZ)
object="etcd-snapshot-$(hostname)-${timestamp}.db"

workdir=$(mktemp -d)
# The snapshot holds every Secret in plain text: it never outlives the script.
trap 'rm -rf "$workdir"' EXIT
snapshot="${workdir}/${object}"

# A snapshot of a live member: etcd keeps serving while it streams a consistent copy.
etcdctl snapshot save "$snapshot" \
  --endpoints=https://127.0.0.1:2379 \
  --cacert="${pki}/ca.crt" \
  --cert="${pki}/healthcheck-client.crt" \
  --key="${pki}/healthcheck-client.key"

sha256=$(sha256sum "$snapshot" | cut -d' ' -f1)
# Object Lock buckets expect an integrity header on every upload.
md5=$(openssl dgst -md5 -binary "$snapshot" | base64)

# The key can only PutObject: a single signed PUT, no HEAD or List before it.
# The credentials go through stdin, never through the command line (visible in ps).
printf 'user = "%s:%s"\n' "$S3_ACCESS_KEY" "$S3_SECRET_KEY" |
  curl --config - \
    --fail-with-body --silent --show-error \
    --aws-sigv4 "aws:amz:${S3_REGION}:s3" \
    --header "x-amz-acl: bucket-owner-full-control" \
    --header "x-amz-content-sha256: ${sha256}" \
    --header "Content-MD5: ${md5}" \
    --upload-file "$snapshot" \
    "${S3_ENDPOINT}/${S3_BUCKET}/${object}"

echo "uploaded s3://${S3_BUCKET}/${object} ($(stat -c %s "$snapshot") bytes, sha256 ${sha256})"

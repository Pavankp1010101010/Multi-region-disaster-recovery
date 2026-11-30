#!/usr/bin/env bash
set -euo pipefail

: "${REPOSITORY:?REPOSITORY must be set}"
: "${RECOVERY_REGION:?RECOVERY_REGION must be set}"
values_file="${1:?Pass the Helm values file}"

mapfile -t digests < <(sed -nE 's/^  digest: "([^"]*)".*$/\1/p' "$values_file")
if [[ ${#digests[@]} -ne 1 || ! ${digests[0]} =~ ^sha256:[0-9a-f]{64}$ ]]; then
  echo "Expected exactly one valid promoted image digest in the values file" >&2
  exit 1
fi

digest="${digests[0]}"
available=0
if result=$(aws ecr describe-images --region "$RECOVERY_REGION" --repository-name "$REPOSITORY" \
  --image-ids "imageDigest=$digest" --query 'imageDetails[0].imageDigest' --output text); then
  if [[ "$result" == "$digest" ]]; then
    available=1
  else
    echo "Recovery ECR returned an unexpected digest" >&2
  fi
else
  echo "Unable to verify the promoted image in recovery ECR" >&2
fi

aws cloudwatch put-metric-data --region "$RECOVERY_REGION" --namespace "MultiRegionDR/ImageReadiness" \
  --metric-name "ImageAvailable" --dimensions "Repository=$REPOSITORY" --value "$available" --unit Count

if [[ "$available" -ne 1 ]]; then
  exit 1
fi
echo "Promoted image is available in recovery ECR"

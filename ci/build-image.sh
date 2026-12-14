#!/usr/bin/env bash
set -euo pipefail

tag="$CI_REGISTRY_IMAGE:$CI_COMMIT_SHORT_SHA-$CI_JOB_ID"
metadata=$(mktemp)
trap 'rm -f -- "$metadata"' EXIT

docker buildx build --pull --platform linux/amd64 --push --tag "$tag" --metadata-file "$metadata" .
digest=$(jq -er '."containerimage.digest" | select(test("^sha256:[0-9a-f]{64}$"))' "$metadata")
printf 'DEPLOY_IMAGE=%s@%s\n' "$CI_REGISTRY_IMAGE" "$digest" > image.env

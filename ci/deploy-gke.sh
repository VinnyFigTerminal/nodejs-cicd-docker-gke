#!/usr/bin/env bash
set -euo pipefail

: "${GCP_WIF_PROVIDER:?Configure o provedor WIF do Google Cloud}"
: "${GCP_SERVICE_ACCOUNT:?Configure a conta de serviço Google}"
: "${GCP_PROJECT_ID:?Configure o projeto Google Cloud}"
: "${GKE_LOCATION:?Configure a região ou zona do cluster}"
: "${GKE_CLUSTER:?Configure o nome do cluster}"
: "${GITLAB_OIDC_TOKEN:?Token OIDC indisponível}"
: "${DEPLOY_IMAGE:?Artefato dotenv de build indisponível}"

if [[ ! "$DEPLOY_IMAGE" =~ ^[a-zA-Z0-9./_:-]+@sha256:[a-f0-9]{64}$ ]]; then
  printf '%s\n' 'A referência da imagem precisa conter um digest SHA-256.' >&2
  exit 1
fi

umask 077
work_dir=$(mktemp -d)
trap 'rm -rf -- "$work_dir"' EXIT
export CLOUDSDK_CONFIG="$work_dir/gcloud"
export KUBECONFIG="$work_dir/kubeconfig"
namespace="${K8S_NAMESPACE:-nodejs-cicd}"

printf '%s' "$GITLAB_OIDC_TOKEN" > "$work_dir/gitlab.jwt"
gcloud iam workload-identity-pools create-cred-config "$GCP_WIF_PROVIDER" \
  --service-account="$GCP_SERVICE_ACCOUNT" \
  --credential-source-file="$work_dir/gitlab.jwt" \
  --output-file="$work_dir/credentials.json"
gcloud auth login --cred-file="$work_dir/credentials.json" --quiet
gcloud container clusters get-credentials "$GKE_CLUSTER" --project="$GCP_PROJECT_ID" --location="$GKE_LOCATION"

sed "s|IMAGE_PLACEHOLDER|${DEPLOY_IMAGE}|g" k8s/app.yaml > "$work_dir/app.yaml"
kubectl --namespace="$namespace" apply --server-side -f "$work_dir/app.yaml"
kubectl --namespace="$namespace" rollout status deployment/nodejs-app --timeout=5m
kubectl --namespace="$namespace" wait --for="jsonpath={.status.loadBalancer.ingress}" service/nodejs-app --timeout=5m
kubectl --namespace="$namespace" get service nodejs-app

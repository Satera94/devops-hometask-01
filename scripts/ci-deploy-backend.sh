#!/usr/bin/env bash
set -euo pipefail

if [[ ! ${SSH_ORIGINAL_COMMAND-} =~ ^deploy-backend[[:space:]]([0-9a-f]{40})$ ]]; then
  echo 'Only deploy-backend with a full commit SHA is allowed' >&2
  exit 64
fi

COMMIT_SHA=${BASH_REMATCH[1]}
IMAGE="satera94/todo-back:sha-${COMMIT_SHA}"
VERSION="sha-${COMMIT_SHA}"
export KUBECONFIG=/home/deploy/.kube/config

PATCH=$(python3 - "$IMAGE" "$VERSION" <<'PY'
import json
import sys

image, version = sys.argv[1:]
print(json.dumps({
    'spec': {
        'template': {
            'spec': {
                'containers': [{
                    'name': 'backend',
                    'image': image,
                    'env': [{'name': 'APP_VERSION', 'value': version}],
                }],
            },
        },
    },
}))
PY
)

kubectl patch deployment/backend --namespace default --type strategic --patch "$PATCH"
kubectl rollout status deployment/backend --namespace default --timeout=180s
kubectl get deployment/backend --namespace default \
  --output=jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'

# k3s deployment

This cluster runs on `ru-vmnano` (`davidov.tech`). The public route is
`Traefik → Ingress → frontend/backend Service → Pods`. Traefik removes `/api`
before forwarding requests to the backend. PostgreSQL uses the `local-path`
PVC `data-postgres-0`.

## Reproduce the ingress controller

Install the maintained Traefik chart. The NodePort configuration is for testing
alongside the old host nginx; the production configuration enables k3s ServiceLB
on ports 80 and 443 after nginx has been stopped and disabled.

```bash
helm repo add traefik https://traefik.github.io/charts
helm repo update traefik
helm upgrade --install traefik traefik/traefik --version 43.3.1 \
  --namespace traefik --create-namespace -f k8s/traefik-values-prod.yaml
```

Install cert-manager v1.22.0 before applying the ClusterIssuer and Ingress:

```bash
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.22.0/cert-manager.yaml
kubectl rollout status deployment/cert-manager -n cert-manager
kubectl rollout status deployment/cert-manager-webhook -n cert-manager
kubectl apply -f k8s/cluster-issuer.yaml
kubectl apply -f k8s/ingress.yaml
```

`k8s/secret.yaml` and `k8s/dockerhub-secret.yaml` are local, ignored files.
Create them from the examples and keep their values out of Git. Apply the
ConfigMaps and Secrets before the workloads. `backend.yaml` requires `IMAGE`
and `APP_VERSION` substitutions, as shown in the CI workflow.

## Verify

```bash
kubectl get nodes,pods,pvc,ingress
kubectl get certificate app-tls
E2E_BASE_URL=https://davidov.tech bash scripts/smoke.sh
```

The single VPS and its `local-path` volume are a single point of failure.
Keep database backups outside the VPS; the PVC alone is not a backup.

## CI access

The `deploy-k8s.yml` workflow uses the GitHub Actions secret `CI_DEPLOY_KEY`.
Its public key is restricted in the VPS `deploy` user's `authorized_keys` to
`scripts/ci-deploy-backend.sh`, which accepts only a full commit SHA and updates
the backend image and version. The runner verifies the VPS host key from
`.github/ci-known-hosts`. The private key is held outside Git and must be added
to the repository's Actions secrets. `KUBE_CONFIG` is no longer used by CI.

# dalsgaard-springboot-helm

Shared Helm chart for Spring Boot apps on the homelab cluster. You write one `values.yaml`
per app (in the gitops repo) and ArgoCD renders this chart with it.

On by default: Deployment, Service, Actuator health probes (management port 8081) and a
Prometheus ServiceMonitor (`/actuator/prometheus`). Everything else is opt-in.

| Feature | Switch | Creates |
|---|---|---|
| Ingress | `ingress.enabled` | Certificate + Traefik IngressRoute (`type: traefik`) or a standard Ingress (`type: standard`) |
| NFS storage | `persistence.enabled` | PVC on the default `nfs-client` class, mounted at `persistence.mountPath`, Recreate strategy |
| PostgreSQL | `database.enabled` | CloudNativePG `Cluster` `<release>-db`, credentials injected as `SPRING_DATASOURCE_*` |
| Vault secrets | `externalSecrets.enabled` | ExternalSecret `<release>-secrets`, loaded with `envFrom` |
| Config files | `configFiles` | ConfigMap mounted at `configMountPath` |
| Autoscaling | `autoscaling.enabled` | HorizontalPodAutoscaler |

All defaults and comments are in [`values.yaml`](values.yaml); examples are in [`examples/`](examples/).

## Using it from ArgoCD

```yaml
sources:
  - repoURL: https://github.com/chrisdalsgaard/dalsgaard-springboot-helm   # renamed repo
    targetRevision: v2.0.0        # always pin a tag
    path: .
    helm:
      releaseName: my-app
      valueFiles:
        - $appvalues/kubernetes/apps/prod/my-app/values.yaml
  - repoURL: https://github.com/chrisdalsgaard/dalsgaard-homelab-gitops
    targetRevision: HEAD
    ref: appvalues
```

The release name becomes the name of the Deployment, Service, certificate and database.

## Notes

### Database
- The app waits for `<release>-db-rw:5432` before it starts, so no `waitForServices` is needed.
- Credentials come from the secret CloudNativePG generates (`<release>-db-app`), not from Vault.
- Databases on NFS work only because the Unraid export keeps real file owners
  (`no_root_squash,no_all_squash`). Set up backups before relying on one.

### Storage
- A single-writer volume cannot be shared by two pods during a rolling update, so the
  strategy is `Recreate` while persistence is on, and `replicaCount` must stay 1.
- If the app runs as a non-root user and cannot write to its folder, turn on
  `persistence.fixPermissions` (a root init container that chowns it to `uid:gid`).

### Keeping data when apps are removed
`persistence.protect` and `database.protect` (both default `true`) add
`argocd.argoproj.io/sync-options: Prune=false,Delete=false`. ArgoCD then neither prunes the
volume or database when it disappears from git, nor deletes it when the Application is deleted.
To really remove one, delete it by hand with kubectl after the app is gone.

### Releasing
Bump `version` in `Chart.yaml`, commit, tag `vX.Y.Z` and push the tag, then change
`targetRevision` in each app. A tag never moves, so apps only change when you change them.

## Changes from v1
- Renamed from `dalsgaard-generic-helm`.
- Ingress is opt-in (`ingress.enabled`); `ingress-route.yaml` became `ingress.yaml`.
- `externalSecrets.enabled` now defaults to `false`.
- `actuator.*` became `management.port`, `metrics.*` and `probes.*`. Set a probe `path` to `""` to turn it off.
- Added persistence, database, config files, security contexts, image pull secrets and scheduling options.

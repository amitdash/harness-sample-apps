# AI Code Canary

Harness CD assets for a risk-tiered Kubernetes canary that gives AI-generated pull requests less initial exposure, a longer observation window, a fail-closed traffic check, Continuous Verification, and automatic rollback. Companion to the blog post *Canary Deployments for AI-Generated Code: How to Limit Blast Radius at 30 PRs a Week*.

## Contents

| Path | What it is |
|---|---|
| `harness/pipelines/ai-generated-canary-pipeline.yaml` | Harness v0 pipeline: one Kubernetes Deployment stage with canary, traffic guards, Verify steps, promotion, and rollback |
| `harness/triggers/github-pr-merge-triggers.yaml` | Two GitHub triggers for PRs merged into `main` that set `ai_generated` from an exact `ai-generated` label match |
| `harness/steps/optional-istio-canary-step.yaml` | Optional `K8sCanaryDeploy` step with Istio routing for an exact 90/10 split |
| `harness/steps/optional-istio-shift-50-step.yaml` | Optional `K8sTrafficRouting` step that shifts the same route to 50/50 |
| `k8s/service-deployment.yaml` | Service and Deployment manifest; the Service selects both stable and canary pods |
| `policy/prod-canary-verify-policy.rego` | OPA policy (Rego v0) requiring a traffic guard and a Verify step after every production canary |
| `policy/prod-canary-verify-policy_test.rego` | Unit tests for the policy |

## Pipeline flow

| `ai_generated` | First canary | Traffic guard | First Verify | Second gate |
|---|---|---|---|---|
| `true` (default) | 5% of pods | Required | 15 min, `HIGH` sensitivity | 50% of pods, guard, 10 min Verify |
| `false` | 10% of pods | Required | 5 min, `HIGH` sensitivity | 50% of pods, guard, 10 min Verify |

If every gate passes, the pipeline deletes the canary and runs a rolling deployment. A failed traffic guard or a `Verification` failure runs `StageRollback`, which deletes the canary and restores the last successful release.

Canary percentages are pod shares, not request shares. With the provided Service, request share roughly follows pod share. Use the optional Istio steps for exact weights.

## Setup

1. Create the Harness [service](https://developer.harness.io/continuous-delivery/use-continuous-delivery/cd-building-blocks/services/create-services), [environment](https://developer.harness.io/continuous-delivery/use-continuous-delivery/cd-building-blocks/environments/create-environments), and [Kubernetes infrastructure](https://developer.harness.io/continuous-delivery/use-continuous-delivery/deploy-services-on-different-platforms/kubernetes/define-your-kubernetes-target-infrastructure), using `k8s/service-deployment.yaml` as the service manifest.
2. Create a [Prometheus health source](https://developer.harness.io/service-reliability-management/use-srm/monitored-services/health-source/prometheus) in a [monitored service template](https://developer.harness.io/service-reliability-management/use-srm/monitored-services/monitored-service-template-quickstart), with error and latency queries split by the `harness.io/track` pod label.
3. Replace every `REPLACE_ME_*` value in the pipeline, triggers, and policy.
4. Turn on **Fail On No Analysis** for each Verify step in the Harness UI. The setting is not part of the v0 pipeline schema, so it is not in the YAML.
5. Optionally import the triggers and attach the policy to a Pipeline policy set with **On Run** and **Error and exit**.

Run a failure drill in a non-production environment before using the pipeline in production: deploy a healthy release, then confirm that a canary with no traffic and a canary with an injected error both roll back.

## Validation

| Check | Result |
|---|---|
| Pipeline against [harness-schema v0 @ 3414120](https://github.com/harness/harness-schema/tree/341412046fa17c8b697b16573173288734ef54d3/v0) | Passed (1 stage, 13 steps) |
| Optional Istio steps against the same schema | Passed |
| Policy unit tests (OPA v0.70.0) | 7/7 passed |
| Traffic guard script with stubbed Prometheus responses | Fails on no series and on too few requests, passes with enough requests |

Run the policy tests from this directory:

```bash
opa test policy/ fixtures:harness/pipelines/ai-generated-canary-pipeline.yaml -v
```

These checks validate structure and policy logic. They do not exercise a live Harness account, cluster, or Prometheus instance.

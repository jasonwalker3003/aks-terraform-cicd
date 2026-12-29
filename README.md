# aks-terraform-cicd

An Azure Kubernetes Service (AKS) cluster built entirely with Terraform: its own network, a system and an autoscaling user node pool, Entra ID sign-in, and pull access to my existing container registry. It's built and destroyed in one evening, as often as needed. Lab work from weeks 12 and 13 of my Azure and DevOps training. A GitHub Actions pipeline builds the app, pushes it to the registry and deploys it to the cluster with Helm, after my approval.

## What it builds

| File | What it does |
|---|---|
| `versions.tf` | Terraform 1.17 or later, and the azurerm provider `~> 5.16` (any 5.x from 5.16, never 6.0). |
| `backend.tf` | Remote state in my existing `tfstate` container, under its own key (`aks-terraform-cicd.tfstate`) so it can't touch my other projects' state. Signs in with Entra ID, with no storage keys. |
| `network.tf` | Reads two things that already exist (my sign-in, and my registry as a **data source**, so Terraform can never delete it), then creates a resource group, a VNet `10.40.0.0/16` and a `/24` subnet for the nodes. |
| `aks.tf` | The cluster, on the Free tier: <br>• **Entra ID sign-in with Azure RBAC**, and local accounts disabled (no shared admin key) <br>• a **system** pool (one node, tainted with `only_critical_addons_enabled`, so it only runs Kubernetes' own add-ons) <br>• an **apps** user pool that the cluster autoscaler grows from 1 to 2 nodes <br>• Azure CNI **overlay** networking (pods get addresses from a separate range, so the subnet stays small) <br>• **AcrPull** for the kubelet identity on my registry <br>• **Azure Kubernetes Service RBAC Cluster Admin** for me, so I can use `kubectl` |
| `variables.tf` | Name, region, Kubernetes version, node size, the registry's name and resource group, and tags. |
| `outputs.tf` | The resource group, cluster name, `MC_` node resource group, registry login server, and the exact `az aks get-credentials` command. |
| `cicd.tf` | The pipeline's three roles: **AcrPush** on the registry, **Cluster User** on the cluster, and **RBAC Writer** on the `demo` namespace only. They're removed with the cluster. |
| `app/`, `chart/demo-app/` | The Node.js app (it prints the commit it was built from) and its Helm chart, with MongoDB on an Azure managed disk. |
| `.github/workflows/` | `check.yml` builds the image and lints the chart on every pull request, with no Azure access. `deploy.yml` deploys from `main`. |
| `autoscaling/` | The demos: `php-apache.yaml` and `hpa.yaml` scale **pods** on CPU (HPA); `fill-node.yaml` reserves CPU until pods can't fit, so the cluster autoscaler adds a **node**. |

No secrets, state or `.tfvars` with real values are in this repo.

## The pipeline

```mermaid
flowchart LR
  PR[Pull request] --> C[Check: build image, lint chart]
  C --> M[Merge to main]
  M --> A{Approval}
  A --> B[Build and push to ACR]
  B --> D[Helm deploy to AKS]
  D --> V[Check the live version]
  D -. unhealthy .-> R[Roll back]
```

![A green Deploy run](docs/deploy-run.png)

- GitHub signs in to Azure with OIDC. There's no stored password.
- The pipeline's identity can push images and change the `demo` namespace only.
- Every image is tagged with its commit ID, and the last step checks that the app is serving that commit.

## Run it

Needs the Azure CLI signed in, Terraform 1.17+, `kubectl` and `kubelogin`.

```bash
az login
export ARM_SUBSCRIPTION_ID=$(az account show --query id --output tsv)
export TF_VAR_deployer_object_id=$(az ad sp list --display-name github-aks-terraform-cicd --query "[0].id" --output tsv)

terraform init
terraform plan          # Plan: 10 to add
terraform apply         # about 10 minutes

eval "$(terraform output -raw get_credentials)"
kubelogin convert-kubeconfig -l azurecli
kubectl get nodes -L agentpool,workload
```

The autoscaling demos:

```bash
kubectl create namespace scaling
kubectl apply -f autoscaling/php-apache.yaml -f autoscaling/hpa.yaml
kubectl --namespace scaling get hpa --watch          # put load on it; replicas rise above 1

kubectl apply -f autoscaling/fill-node.yaml
kubectl --namespace scaling scale deployment fill --replicas=3   # a pod goes Pending, a second apps node joins
kubectl --namespace scaling scale deployment fill --replicas=0   # the extra node is removed after about 3 minutes
```

## Tear it down

```bash
terraform destroy       # Destroy complete! Resources: 10 destroyed.
az group list --query "[?starts_with(name, 'rg-aks-w12') || starts_with(name, 'MC_rg-aks-w12')].name" --output tsv
```

The second command should print nothing once Azure has finished (a few minutes). The registry isn't in this state, so it and its images are kept.

## Cost

The Free tier has no charge for the cluster management. The cost is the node VMs: two `Standard_D2s_v3` nodes (three while the autoscaler demo runs), plus their disks and the load balancer. That's roughly **£0.20–0.30 an hour** while the cluster is up, so an evening's lab costs about £1, but leaving it running would cost well over £100 a month. Check the [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/) for current prices. That's why the cluster is destroyed after every session and rebuilt with `terraform apply` the next day.

## What I learned

- **Own only what the project owns.** The registry is a data source and the state has its own key, so destroying the cluster every night can't delete my images or another project's resources.
- **A system pool tainted with `only_critical_addons_enabled` keeps apps away from CoreDNS and the other add-ons**, so a busy or broken app can't take down the cluster's own plumbing.
- **The HPA scales pods and the cluster autoscaler scales nodes.** The HPA measures CPU against each pod's request, so requests are essential. The autoscaler adds a node when pods are Pending and removes one when it's been unneeded for a while. Terraform doesn't set the apps pool's node count, so `plan` stays clean while the autoscaler changes it.
- **A pipeline that deploys needs a gate, an identity and a check.** Pull requests prove the build with no Azure access; after merging, the deploy waits for my approval in the `production` environment, signs in with OIDC (a federated credential that only trusts that environment), and finishes by asking the app which commit it's serving.

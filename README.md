# Pathnex EKS | Datadog with multistage GitHub Actions

## Continue the existing lab

Use the existing **pathnex-eks-github-actions-multistage** GitHub repository. This version uses the same cluster (pathnex-eks-stages in Mumbai), role and five S3 state keys as the December 23 pipeline. Keep one repository in control of that state. The original [standalone lab](standalone/README.md) uses separate local state and creates a second cluster. Skip it for CI/CD.

1. From the multistage checkout, push the prepared branch with `git push -u origin datadog-lab`. Open a pull request to protected main. Review the checks and merge. Pushes no longer provision infrastructure. The manual workflows appear on the default branch.
2. In **Settings → Secrets and variables → Actions**, add a repository secret **DD_API_KEY** from Datadog Organization Settings → API Keys. Set repository variable **DD_SITE** to your site domain, for example `datadoghq.eu` or `us5.datadoghq.com`. US1 defaults to `datadoghq.com`. Keep the existing AWS, S3 and GHCR settings.
3. Run **Actions → Datadog on existing EKS → Run workflow → main → check**. Verify the account, nodes and Pathnex rollout. If the AWS role cannot connect, check OIDC trust and cluster access before proceeding. If the cluster was destroyed, follow the full deployment section.
4. For a running lab, choose **install** in the same workflow. Approve **apply**. This validates the API key, creates a Kubernetes Secret in the dedicated datadog namespace, installs the pinned Helm chart and checks both agents and the API. Reserve that namespace and release for this lab. It leaves Terraform, the worker, the API image and any existing Prometheus/Grafana releases unchanged. Check available capacity first. If the node is full, the Helm install may time out.
5. Look for `kube_cluster_name:pathnex-eks-stages` in Datadog Kubernetes Explorer and `kube_namespace:pathnex` in Logs Explorer. Only the application namespace is selected for container logs. Allow several minutes for ingestion. Agent health alone does not confirm ingestion.
6. To uninstall only Datadog, choose **remove** and approve **destroy**. The release and API key Secret are removed. The cluster keeps running and billing continues.

## Full deployment after teardown or for a fresh lab

Review [permissions.json](setup/permissions.json) with your account and bucket substitutions. Update the existing GitHub IAM role for EC2 launch template permissions before provisioning. Keep yesterday's trust policy if using the same repository. Confirm branch protection and reviewers for apply and destroy.

Run **Deploy the EKS lab → identity** on main, verify the account, then run **deploy**. Review and approve each changed plan. The pipeline runs Python tests, Terraform and Helm checks, advisory Trivy scans, Docker build and GHCR publish. It provisions IAM → cluster → nodes → add-ons → access, deploys the API by digest, installs Datadog and smoke tests the API on the cluster. API NodePort 30081 defaults to VPC access.

The full path uses one t3a.small Spot node with an encrypted 20 GiB gp3 root volume, one API replica and a reduced add-on set. On an existing cluster this can replace the node group and remove add-ons, interrupting the API. Use the monitoring-only workflow for a running class. Avoid full deploy while the previous monitoring stack is installed. For a disposable reset, use the destroy workflow first only if you intend to delete the whole lab.

## Optional load test

With write access to the lab cluster, verify the context and run one job at a time. Each runs for five minutes. Compare CPU and memory in Kubernetes Explorer. The viewer role is read-only.

```sh
aws eks update-kubeconfig --region ap-south-1 --name pathnex-eks-stages
kubectl config current-context
kubectl apply -f cpu-stress.yaml
kubectl -n pathnex wait --for=condition=complete job/cpu-stress --timeout=7m
kubectl apply -f memory-stress.yaml
```

## Whole lab cleanup

Run **Destroy the EKS lab** on protected main and type `pathnex-eks-stages`. This checks state ownership and ingress, removes Datadog, legacy monitoring releases and the API, then destroys the five components in reverse order. Approve only if the entire lab can be deleted. The bucket, saved plan archives, GHCR images and GitHub role remain.

## First setup for a new GitHub repository only

1. Create a new empty GitHub repository or fork this lab. Keep deployment credentials out of the source tree. Enable Actions and protect `main`. Restrict who can merge changes to code and workflows. On an unprotected branch only checks run.
2. Under **Settings → Environments**, create **apply** and **destroy**. Restrict both to branch `main` and configure required reviewers before granting AWS permissions. For a solo lab allow self-review. Without required reviewers GitHub can apply changes immediately.
3. Create or reuse a private, versioned S3 bucket with public access blocked. Use a dedicated IAM role for this repository. Use the AWS IAM OIDC provider `token.actions.githubusercontent.com` with audience `sts.amazonaws.com`.
4. Make local copies of [trust.json](setup/trust.json) and [permissions.json](setup/permissions.json) outside the repo. Replace `ACCOUNT_ID` with your AWS account number and `STATE_BUCKET` with the bucket name. Replace `REPOSITORY_SUBJECT` with your GitHub OIDC repository identifier. For immutable subjects use `OWNER@OWNER_ID/REPO@REPO_ID`. Legacy subjects use `OWNER/REPO`. Get the IDs for a public repository with the command below.
5. In IAM create a role using the customized trust document as the custom trust policy. Review and attach the customized permissions document as an inline policy. It grants provisioning permissions to the trusted main branch as well as the approval environments. Protect main carefully. Use the same role for creation, deployment and cleanup so Kubernetes recognizes the cluster creator.
6. Set the following under **Settings → Secrets and variables → Actions**. Give the repository permission to publish GHCR packages. The workflow pushes via the built-in GitHub token.

```sh
curl -fsSL https://api.github.com/repos/OWNER/REPO |
  jq -r '"\(.owner.login)@\(.owner.id)/\(.name)@\(.id)"'
```

| Type | Name | Value |
|---|---|---|
| Variable | AWS_ROLE_ARN | New GitHub Actions IAM role ARN |
| Variable | TF_STATE_BUCKET | Private bucket name |
| Variable | TF_STATE_REGION | Bucket region if different from ap-south-1 |
| Variable | LAB_VIEWER_ARN | Optional existing IAM user or role ARN for read-only Kubernetes access. Omit the creator role here. |
| Variable | PATHNEX_APP_SOURCE_CIDR | Optional allowed IPv4 network for TCP 30081 |
| Secret | PATHNEX_REGISTRY_USER | GitHub username with package read access |
| Secret | PATHNEX_REGISTRY_TOKEN | Classic PAT with read:packages for Kubernetes pulls |

The EKS API accepts authenticated connections over a public endpoint to support GitHub-hosted runners. NodePort ingress defaults to the VPC CIDR. Keep HTTP access private. The app image is shared as a one-day GitHub artifact between build, scan and publish. Anyone with repository read access can read artifacts and logs. Never bake secrets into the image or print them in Terraform output.


## Local checks

Run `bash ci/check.sh` with Python 3, Helm, jq and Terraform installed. Run `actionlint` from the repo root to validate the workflows. Terraform initialization for these checks disables the backend.

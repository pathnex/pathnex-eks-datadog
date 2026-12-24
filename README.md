# Teach Datadog on Amazon EKS with GitHub Actions

Deploy a Python API, find a failed HTTP request in Datadog, and compare CPU and memory usage during controlled five-minute tests. All classroom exercises run from GitHub Actions.

This independent lab creates **pathnex-eks-datadog** in Mumbai with one **c7i-flex.large Spot** worker and a 20 GiB encrypted gp3 root disk. Use an AWS account with a default VPC and public subnets in at least two availability zones. Use one deployment per AWS account in this region. EKS, EC2, storage and Datadog ingestion can incur charges. A second running cluster adds separate costs.

The S3 bucket and AWS OIDC provider can be reused. Create a dedicated role for this GitHub repository. The five Terraform components use separate keys under `pathnex/datadog/state/`. Reviewed plans use `pathnex/datadog/plans/`. No other project needs changes. The optional standalone directory is a separate local exercise with its own infrastructure. Skip it during this class.

## 1. Configure GitHub and AWS

1. Create an empty **pathnex-eks-datadog** repository and push this checkout to its main branch. Keep deployment credentials out of the source tree. Enable Actions and protect `main`. Restrict who can merge changes to code and workflows. On an unprotected branch only checks run.
2. Under **Settings → Environments**, create **apply** and **destroy**. Restrict both to branch `main` and configure required reviewers before granting AWS permissions. For a solo lab allow self-review. Without required reviewers GitHub can apply changes immediately.
3. Create or reuse a private, versioned S3 bucket with public access blocked. Use a dedicated IAM role for this repository. Use the AWS IAM OIDC provider `token.actions.githubusercontent.com` with audience `sts.amazonaws.com`.
4. Make local copies of [trust.json](setup/trust.json) and [permissions.json](setup/permissions.json) outside the repo. Replace `ACCOUNT_ID` with your AWS account number and `STATE_BUCKET` with the bucket name. Replace `REPOSITORY_SUBJECT` with your GitHub OIDC repository identifier. For immutable subjects use `OWNER@OWNER_ID/REPO@REPO_ID`. Legacy subjects use `OWNER/REPO`. Get the IDs for a public repository with the command below.
5. In IAM create a role using the customized trust document as the custom trust policy. Review and attach the customized permissions document as an inline policy. It grants provisioning permissions to the trusted main branch as well as the approval environments. Protect main carefully. The access plan grants AWS_ROLE_ARN AmazonEKSClusterAdminPolicy on this lab cluster for Helm, CRDs and RBAC. Anyone who can assume that role gains cluster administration. Use a dedicated role for creation, deployment and cleanup.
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
| Variable | LAB_VIEWER_ARN | Optional existing IAM user or role ARN for read-only Kubernetes access. Leave blank or use a different principal from AWS_ROLE_ARN. |
| Variable | PATHNEX_APP_SOURCE_CIDR | Optional allowed IPv4 network for TCP 30081 |
| Secret | DD_API_KEY | Datadog organization API key |
| Variable | DD_SITE | Site domain without https://, such as uk1.datadoghq.com (UK1), datadoghq.eu or us5.datadoghq.com. Defaults to datadoghq.com for US1. |
| Secret | PATHNEX_REGISTRY_USER | GitHub username with package read access |
| Secret | PATHNEX_REGISTRY_TOKEN | Classic PAT with read:packages for Kubernetes pulls |

The EKS API accepts authenticated connections over a public endpoint to support GitHub-hosted runners. NodePort ingress defaults to the VPC CIDR. Keep HTTP access private. The app image is shared as a one-day GitHub artifact between build, scan and publish. Anyone with repository read access can read artifacts and logs. Never bake secrets into the image or print them in Terraform output.


## 2. Deploy from protected main

1. Open **Actions → Deploy the Datadog EKS lab → Run workflow**. Select **identity**. Check the AWS account and role in the output. If identity is skipped, confirm main is protected.
2. Run **deploy**. Review checks, Docker build, advisory Trivy reports and GHCR publication. Approve each changed Terraform plan under **Review deployments → apply**. IAM, cluster, worker, add-ons and access run in order.
3. Watch the API rollout, approve the Datadog installation and check Agent health and the API smoke test. The key is supplied through a Kubernetes Secret. The chart collects logs only from the pathnex namespace.
4. Open Kubernetes Explorer in Datadog. Filter by `kube_cluster_name:pathnex-eks-datadog`. Locate the worker and the pathnex pod. Allow several minutes for ingestion. If data is absent, check DD_SITE and the API key. Use **Datadog on existing EKS → check** for pod status or **install** to retry on this lab cluster.

Pushes do not deploy infrastructure. Pull requests run checks. If Spot capacity is unavailable, review available instance types in terraform/nodes/main.tf. A change to instance types can replace the worker.

## Kubernetes dashboard

[Pathnex | Kubernetes on EKS](deploy/datadog/dashboard.json) contains 15 data widgets. Choose one publishing method.

- **Import in UK1** — Open [Dashboards](https://uk1.datadoghq.com/dashboard/lists), create an empty dashboard, then select **Settings → Import dashboard JSON** and upload the file. Import replaces the selected dashboard's contents.
- **GitHub Actions** — Set DD_SITE to `uk1.datadoghq.com` and add DD_APP_KEY as an Actions secret alongside DD_API_KEY. Use an application key with dashboard read/write access. Run **Publish Kubernetes dashboard** on protected main and approve apply. Leave the ID empty once to create the dashboard. Save the link and ID from the job summary. Supply that ID on future runs to replace the managed dashboard with the repository version. Blank IDs create another copy. This workflow does not touch AWS.

Start with the last hour and all namespaces. Compare the cluster node count with desired and available replicas. Select `pathnex` in the namespace filter to isolate app usage. The final row always follows the pathnex namespace on the selected cluster. Run the exercises below and compare the API baseline with each stress job. Job series are absent until the jobs run. Restarts are cumulative per current pod, not a count of new incidents. The request list needs indexed container logs. Check Logs Explorer for `kube_namespace:pathnex` if it is empty.

The dashboard remains after cluster teardown. Delete it separately in Datadog if no longer needed.

## 3. Run the classroom exercises

Open **Actions → Datadog classroom exercises** on main. Choose one exercise at a time and approve the apply environment. Show the class the baseline before each run.

| Exercise | What to demonstrate | Expected result |
|---|---|---|
| logs | In Logs Explorer search `kube_namespace:pathnex "class-missing"` and compare with the workflow output | Five 404 responses for /class-missing and five 200 responses for / |
| cpu | In Metrics Explorer graph `kubernetes.cpu.usage.total` filtered by `kube_container_name:cpu-stress` | Usage approaches the 0.5 CPU limit for five minutes |
| memory | Graph `kubernetes.memory.working_set` filtered by `kube_container_name:memory-stress` | The process holds about 128 MiB plus runtime overhead |

Scope graphs to `kube_cluster_name:pathnex-eks-datadog`. Jobs are deleted five minutes after completion. Wait for deletion before repeating the same stress test.

For an alert exercise, create a metric monitor before starting the CPU job. Set the threshold to 0.25 CPU (250 million nanocores), disable the full-window requirement and resolve on missing data. Leave notification recipients empty for practice.

```text
avg(last_1m):avg:kubernetes.cpu.usage.total{kube_cluster_name:pathnex-eks-datadog,kube_container_name:cpu-stress} > 250000000
```

Ask students to explain why the graph stops reporting when the job exits. Check the monitor history and delete the practice monitor afterward.

## 4. Clean up

**Datadog on existing EKS → remove** uninstalls the agents and deletes their API key Secret. The AWS cluster continues billing.

To end the class, run **Destroy the Datadog EKS lab** on main, enter `pathnex-eks-datadog` and approve the destroy plans. Check the final cluster removal job. The S3 bucket and archived plans, GitHub IAM role, GHCR images and Datadog monitors remain.

## Local checks

Run `bash ci/check.sh` with Python 3, Helm, jq and Terraform installed. Run `actionlint` from the repo root to validate the workflows. Terraform initialization for these checks disables the backend.

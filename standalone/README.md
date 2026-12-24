# Datadog monitoring on Amazon EKS

Build a training cluster, collect Kubernetes metrics, find an NGINX 404 in Datadog and trigger a CPU alert. AWS infrastructure and Datadog ingestion can incur charges. Use a disposable account and clean up after class.

## 1. Create the cluster

Use Terraform 1.5+, AWS CLI v2, kubectl, Helm and Bash or Zsh. You need EKS, EC2 and IAM permissions, a default VPC with public subnets in two or more availability zones and a Datadog API key.

Defaults in variables.tf select ap-south-1 and pathnex-datadog. Override them in terraform.tfvars if needed. Use a unique lowercase cluster name per student. EKS chooses its default Kubernetes version. The managed group requests one t3a.small Spot node with a 20 GiB encrypted gp3 root disk. The disk is deleted when the node terminates. EKS control plane charges continue while the cluster exists. The Kubernetes API allows public connections from all IPs and requires authentication. Narrow public_access_cidrs in eks.tf to your public IP range before applying if appropriate.

```sh
aws sts get-caller-identity
terraform init
terraform validate
terraform plan
terraform apply
CLUSTER=$(terraform output -raw cluster_name)
aws eks update-kubeconfig --region "$(terraform output -raw region)" --name "$CLUSTER"
kubectl config current-context
kubectl get nodes
```

Check that the context points to your lab and the node is Ready. If Spot capacity is unavailable, change capacity_type in nodegroup.tf to ON_DEMAND and apply again.

## 2. Install Datadog

Set DD_SITE to your organization's ingestion site (for example datadoghq.eu for EU). Run the following in the same terminal. The hidden prompt reads the API key into a shell variable and passes it through stdin. Avoid shell tracing during this step.

```sh
DD_SITE=datadoghq.com
kubectl create namespace datadog
printf 'Datadog API key: '
read -rs DD_API_KEY
printf '\n'
printf '%s' "$DD_API_KEY" | kubectl -n datadog create secret generic datadog-secret --from-file=api-key=/dev/stdin
unset DD_API_KEY

helm repo add datadog https://helm.datadoghq.com
helm repo update datadog
helm upgrade --install datadog datadog/datadog --version 3.276.0 \
  -n datadog -f datadog-values.yaml \
  --set-string datadog.site="$DD_SITE" --set-string datadog.clusterName="$CLUSTER" \
  --wait --timeout 10m
kubectl -n datadog get pods
kubectl -n datadog exec daemonset/datadog -c agent -- agent status
```

Look for the cluster in Datadog Kubernetes Explorer after a few minutes. If data is missing, check the Agent status for authentication errors and confirm the API key and site belong to the same organization.

## 3. Find a failed request

```sh
kubectl create namespace monitoring-lab
kubectl apply -f nginx/
kubectl -n monitoring-lab rollout status deployment/nginx
kubectl -n monitoring-lab port-forward deployment/nginx 8080:80
```

In another terminal run the following commands.

```sh
curl -i http://localhost:8080/
curl -i http://localhost:8080/missing
kubectl -n monitoring-lab logs deployment/nginx
```

Compare the 200 and 404 responses with Logs Explorer using `service:lab-nginx "/missing"`. The pod annotation opts NGINX into log collection. Stop port forwarding with Ctrl+C.

## 4. Trigger and recover a monitor

In Datadog create a metric monitor using the query below. Select a one-minute evaluation window, disable the full-window requirement and choose to resolve on missing data. Save without notification recipients for individual practice.

```text
avg(last_1m):avg:kubernetes.cpu.usage.total{kube_namespace:monitoring-lab,kube_container_name:cpu-stress} > 250000000
```

The threshold represents 0.25 CPU in nanocores. Add a cluster filter if students share a Datadog organization. Run one job at a time to conserve memory on the 2 GiB node. Sample usage after about a minute.

```sh
kubectl apply -f cpu-stress.yaml
kubectl -n monitoring-lab get jobs
kubectl -n monitoring-lab top pods
```

After the CPU job finishes, run `kubectl apply -f memory-stress.yaml` and repeat the usage check. If pods stay Pending, check pod events for insufficient resources and use t3a.medium if needed.

Expect close to 500m CPU for cpu-stress and at least 128 MiB for memory-stress. Graph the CPU metric and kubernetes.memory.working_set in Metrics Explorer filtered by kube_namespace:monitoring-lab. Check alert history as the jobs run for five minutes and then stop reporting. To repeat, delete both jobs before applying again.

## 5. Clean up

Delete the practice monitor in Datadog. Confirm the current Kubernetes context is still the lab before removing its namespaces.

```sh
kubectl config current-context
kubectl delete namespace monitoring-lab
helm uninstall datadog -n datadog
kubectl delete namespace datadog
terraform destroy
terraform state list
```

The final command should return no managed resources.

# dd-attack-path-lab

A deliberately insecure lab for AWS and Azure that lights up an **attack path** in Datadog
Cloud Security: a public VM running a vulnerable Docker app, whose identity can read cloud
storage full of synthetic SSNs. One shared app (`app/`), one Terraform config per cloud
(`infra/aws/terraform`, `infra/azure/terraform`).

> **Sandbox AWS accounts / Azure subscriptions only.** Everything here is vulnerable on purpose.
> Run `make destroy` (and `make destroy CLOUD=azure`) when you're done.

## Prerequisites

- Terraform >= 1.10, AWS CLI v2 + Session Manager plugin, credentials for a sandbox account
- Datadog: AWS integration with Cloud Security on, plus Agentless Scanning with
  Sensitive Data Scanner for cloud storage in the lab's region (see `CLAUDE.md`)

## Quickstart

```bash
cp infra/aws/terraform/terraform.tfvars.example infra/aws/terraform/terraform.tfvars   # edit owner, region, profile
make init             # state is in S3 (infra/aws/terraform/versions.tf)
make plan
make apply            # ~5 min until the app answers on app_url
make output           # app_url, instance ARN, bucket name
make scan             # optional: on-demand Agentless scan (DD_API_KEY, DD_APP_KEY, DD_SITE)
```

Then in Datadog: **Security > Cloud Security** for misconfigurations, vulnerabilities and
the attack path; **Sensitive Data Scanner > Findings** for the SSN match in S3.

### Scenario 02: CI/CD to ECS (optional)

```bash
# infra/aws/terraform/terraform.tfvars: enable_ecs = true   (needs TF_VAR_datadog_api_key)
make plan && make apply
gh secret set DD_API_KEY          # prompted, not echoed
gh secret set DD_APP_KEY          # app key with the appsec_vm_read scope
make gh-vars                      # repo variables from terraform outputs
gh workflow run ecs-build-scan-deploy.yml          # or push a change under app/ to main
terraform -chdir=infra/aws/terraform output -raw ecs_app_url
```

Then in Datadog: CI scan results under **Cloud Security > Vulnerabilities**, the
`todo-app-ecs` service in APM, and a second attack path through the ALB.

### Scenario 03: Azure VM (optional)

```bash
az login
make azure-state                                   # once: Terraform state backend in Azure Storage
cp infra/azure/terraform/terraform.tfvars.example infra/azure/terraform/terraform.tfvars   # subscription_id, owner
make init CLOUD=azure
make plan CLOUD=azure && make apply CLOUD=azure    # ~5 min until the app answers
make traffic ARGS="--target azure"
```

Then, in Datadog, mark the blob container (`terraform -chdir=infra/azure/terraform output -raw storage_container_id`)
as a crown jewel (**Cloud Security > Crown Jewels**); Sensitive Data Scanner doesn't scan Azure. The Azure
integration's app registration also needs Microsoft Graph application permissions (see CLAUDE.md, Datadog setup step 6).

## Teardown

```bash
make destroy
```

See [`docs/misconfigurations.md`](docs/misconfigurations.md) for what is broken and why,
and [`docs/roadmap.md`](docs/roadmap.md) for what's next.

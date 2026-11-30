# dd-attack-path-lab

A deliberately insecure AWS lab that lights up an **attack path** in Datadog Cloud Security:
a public EC2 instance running a vulnerable Docker app, whose role can read an S3 bucket
full of synthetic SSNs.

> **Sandbox AWS accounts only.** Everything here is vulnerable on purpose.
> Run `make destroy` when you're done.

## Prerequisites

- Terraform >= 1.10, AWS CLI v2 + Session Manager plugin, credentials for a sandbox account
- Datadog: AWS integration with Cloud Security on, plus Agentless Scanning with
  Sensitive Data Scanner for cloud storage in the lab's region (see `CLAUDE.md`)

## Quickstart

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars   # edit owner, region, profile
make init             # state is in S3 (terraform/versions.tf); first time from local state: terraform -chdir=terraform init -migrate-state
make plan
make apply            # ~5 min until the app answers on app_url
make output           # app_url, instance ARN, bucket name
make scan             # optional: on-demand Agentless scan (DD_API_KEY, DD_APP_KEY, DD_SITE)
```

Then in Datadog: **Security > Cloud Security** for misconfigurations, vulnerabilities and
the attack path; **Sensitive Data Scanner > Findings** for the SSN match in S3.

### Scenario 02: CI/CD to ECS (optional)

```bash
# terraform/terraform.tfvars: enable_ecs = true   (needs TF_VAR_datadog_api_key)
make plan && make apply
gh secret set DD_API_KEY          # prompted, not echoed
gh secret set DD_APP_KEY          # app key with the appsec_vm_read scope
make gh-vars                      # repo variables from terraform outputs
gh workflow run ecs-build-scan-deploy.yml          # or push a change under aws/app/ to main
terraform -chdir=terraform output -raw ecs_app_url
```

Then in Datadog: CI scan results under **Cloud Security > Vulnerabilities**, the
`todo-app-ecs` service in APM, and a second attack path through the ALB.

## Teardown

```bash
make destroy
```

See [`docs/misconfigurations.md`](docs/misconfigurations.md) for what is broken and why,
and [`docs/roadmap.md`](docs/roadmap.md) for what's next.

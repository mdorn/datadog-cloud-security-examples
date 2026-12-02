# Intentional misconfigurations

Every weakness in this lab is on purpose. Each one is marked `# INTENTIONAL:` in code.
"Expected finding" is what Datadog should report; confirm the exact rule names in the
Datadog UI after the first scan and update this table.

## Scenario 01: public EC2 to sensitive S3

| # | Where | Weakness | Expected Datadog finding |
|---|---|---|---|
| 1 | `infra/aws/terraform/network.tf` | SG allows 0.0.0.0/0 on tcp/80 | Misconfiguration: SG open to the internet; host marked publicly accessible |
| 2 | `infra/aws/terraform/network.tf` | Subnet auto-assigns public IPs | Misconfiguration: subnet maps public IPs on launch |
| 3 | `infra/aws/terraform/network.tf` | No VPC flow logs | Misconfiguration: VPC flow logging disabled |
| 4 | `infra/aws/terraform/ec2.tf` | Public IP on an IGW-routed subnet | Feeds "publicly accessible" in the attack path |
| 5 | `infra/aws/terraform/ec2.tf` | IMDSv1 allowed (`http_tokens = "optional"`) | Misconfiguration: EC2 should require IMDSv2 |
| 6 | `infra/aws/terraform/ec2.tf` | Root EBS volume unencrypted | Misconfiguration: EBS volume not encrypted (skipped if account default encryption is on) |
| 7 | `infra/aws/terraform/ec2.tf` + `variables.tf` | Ubuntu 22.04 AMI from 2023 | Host vulnerabilities (kernel, openssl, glibc, sudo...) |
| 8 | `infra/shared/templates/user_data.sh.tftpl` | unattended-upgrades disabled | Keeps #7 from self-healing |
| 9 | `infra/aws/terraform/iam.tf` | Web host role can `s3:GetObject` / `s3:ListBucket` on the sensitive bucket (granted twice: inline **and** a customer-managed policy, to test which one Datadog's `can_read` edge uses) | Edge from host to sensitive data in the attack path |
| 10 | `infra/aws/terraform/s3.tf` | No versioning, no access logging | Misconfiguration: S3 versioning / access logging |
| 11 | `data/customer_records.txt` + `.csv` | 25 synthetic SSNs in S3 (same records, text and CSV) | Sensitive Data Scanner: US Social Security Number |
| 12 | `app/Dockerfile` | `python:3.9-buster` base (EOL Debian 10 + Python 3.9) | Container image vulnerabilities (OS packages) |
| 13 | `app/Dockerfile` | Explicit apt installs frozen at buster versions (imagemagick, libxml2, openssl, curl, sudo, git) | Container image vulnerabilities (OS packages) |
| 14 | `app/Dockerfile` | Container runs as root | Container misconfiguration (if the Agent is installed) |
| 15 | `app/requirements.txt` | Flask 1.1.4, Werkzeug 1.0.1, Jinja2 2.11.3, PyYAML 5.3.1 (critical), requests 2.19.1, urllib3 1.23, gunicorn 19.9.0 | Library vulnerabilities (critical and high) |
| 16 | `app/app.py` (`GET /search`) | SQL injection: `q` interpolated into a `SELECT` with an f-string | SAST `python-security/variable-sql-statement-injection` (high); IAST SQL injection vulnerability once `/search` gets traffic; App and API Protection SQLi attack traces/signals for injection payloads |
|  | `scripts/generate_traffic.py` (`make traffic`) | Drives #16: normal searches (IAST reports the vuln from these) and read-only injection payloads (AAP attack traces) | Filter on User-Agent `dd-attack-path-lab-traffic/1.0` |
| 17 | `app/app.py` | `TODO_DB` falls back to a hard-coded `/tmp/todos.db` | SAST `python-security/hardcoded-tmp-file` (medium) |

### The attack path in one line

Internet → public EC2 (#1, #4) with critical vulns (#7, #12, #15) and IMDSv1 (#5) →
instance role credentials (#9) → S3 bucket with SSNs (#11).

## Scenario 02: CI/CD to ECR and ECS (`enable_ecs = true`)

The app image and its weaknesses (#12 to #17) are the same. The image is built and scanned
in GitHub Actions and runs as `todo-app-ecs`.

| # | Where | Weakness | Expected Datadog finding |
|---|---|---|---|
| E1 | `infra/aws/terraform/scenarios/ecs/cluster.tf` + root `variables.tf` | Amazon Linux 2 ECS-optimized AMI from 2023 (AL2 EOL 2026-06-30, old Docker/containerd/ECS agent) | Host vulnerabilities on the container instance |
| E2 | `infra/aws/terraform/scenarios/ecs/templates/ecs_user_data.yaml.tftpl` | `repo_upgrade: none` (no first-boot security updates) | Keeps E1 from self-healing |
| E3 | `infra/aws/terraform/scenarios/ecs/cluster.tf` | IMDSv1 allowed on the launch template | Misconfiguration: EC2 should require IMDSv2 |
| E4 | `infra/aws/terraform/scenarios/ecs/cluster.tf` | Root EBS volume unencrypted | Misconfiguration: EBS volume not encrypted |
| E5 | `infra/aws/terraform/scenarios/ecs/cluster.tf` | Container instance has a public IP | Feeds exposure in the attack path |
| E6 | `infra/aws/terraform/scenarios/ecs/cluster.tf` | Container Insights disabled | Misconfiguration: ECS cluster Container Insights |
| E7 | `infra/aws/terraform/scenarios/ecs/ecr.tf` | Mutable image tags | Misconfiguration: ECR tag immutability |
| E8 | `infra/aws/terraform/scenarios/ecs/ecr.tf` | No scan on push | Misconfiguration: ECR image scanning |
| E9 | `infra/aws/terraform/scenarios/ecs/alb.tf` | Internet-facing ALB, SG 0.0.0.0/0:80 | "Publicly accessible" in the attack path |
| E10 | `infra/aws/terraform/scenarios/ecs/alb.tf` | HTTP listener only, no HTTPS | Misconfiguration: ALB should use HTTPS |
| E11 | `infra/aws/terraform/scenarios/ecs/alb.tf` | No access logs | Misconfiguration: ALB access logging |
| E12 | `infra/aws/terraform/scenarios/ecs/alb.tf` | `drop_invalid_header_fields = false`, no deletion protection | Misconfiguration: ALB header / deletion protection |
| E13 | `infra/aws/terraform/scenarios/ecs/iam.tf` | App task role can `s3:GetObject` / `s3:ListBucket` on the sensitive bucket | Edge from container to sensitive data |
| E14 | `infra/aws/terraform/scenarios/ecs/app.tf` | Log group without KMS | Misconfiguration: CloudWatch log group encryption |
| E15 | `infra/aws/terraform/scenarios/ecs/datadog_agent.tf` | Secret uses the AWS-managed key | Misconfiguration: Secrets Manager CMK |
| E16 | `.github/workflows/ecs-build-scan-deploy.yml` | Scan is report-only by default (`fail_on = none`) | CI scan results in Cloud Security Vulnerabilities; vulnerable image still deploys |
| E18 | `infra/aws/terraform/scenarios/ecs/iam.tf` | **Container instance role** can also read the sensitive bucket (any container can use it via IMDSv1, hop limit 2; inline **and** managed, same experiment as #9) | The IAM edge Datadog evaluates for the ECS attack path (task roles aren't modeled) |
| E17 | `infra/aws/terraform/scenarios/ecs/github_oidc.tf` | `ecs:RegisterTaskDefinition` on `*` (AWS has no resource-level scoping) | Possible IAM finding (expected, scoped as far as AWS allows) |

### The attack path in one line

Internet → public ALB (E9) → container instance with critical vulns (E1; image #12, #15) and
IMDSv1 (E3) → instance role credentials (E18; the task role E13 is the app's own path) → S3
bucket with SSNs (#11).

## Scenario 03: Azure VM to sensitive storage (`CLOUD=azure`)

Same app image and boot script as scenario 01 (#8, #12 to #17 apply), as `todo-app-azure`.

| # | Where | Weakness | Expected Datadog finding |
|---|---|---|---|
| A1 | `infra/azure/terraform/network.tf` | NSG allows 0.0.0.0/0 on tcp/80 | Misconfiguration: NSG open to the world; VM publicly accessible |
| A2 | `infra/azure/terraform/network.tf` | Public IP on the VM's NIC | Feeds "publicly accessible" in the attack path |
| A3 | `infra/azure/terraform/network.tf` | No NSG / VNet flow logs | Misconfiguration: flow logging |
| A4 | `infra/azure/terraform/variables.tf` + `vm.tf` | Ubuntu 22.04 image from December 2023 (`22.04.202312060`) | Host vulnerabilities |
| A5 | `infra/azure/terraform/storage.tf` | Min TLS 1.0, shared key access on, public network access, no versioning/soft delete, no infrastructure encryption | Storage account misconfigurations |
| A6 | `infra/azure/terraform/vm.tf` | No encryption at host, no disk encryption set, image-default patching | VM / disk encryption and patching misconfigurations |
| A7 | `infra/azure/terraform/iam.tf` | VM managed identity has Storage Blob Data Reader on the storage account | Edge from VM to sensitive storage |
| A8 | `infra/azure/terraform/storage.tf` + `data/` | Synthetic SSNs in `customer-records/exports/` | Crown jewel storage: mark the **blob container** by hand (Sensitive Data Scanner is S3-only; the rule matches `azure_storage_blob_container @is_crown_jewel:true`) |

### The attack path in one line

Internet → public Azure VM (A1, A2) with critical vulns (A4, #12, #15) → managed identity
(A7, a Graph service principal: needs the integration's Graph permissions) → blob container
with SSNs (A8, marked crown jewel).

## Not done on purpose (safety)

- No SSH, no key pair, no Flask debug mode, no RCE-style endpoints.
- The one injectable query (#16) is a read-only `SELECT` on the to-do SQLite file. No
  stacked queries, no extension loading, nothing sensitive in that database.
- Bucket stays private (public access block on). Exposure is through the role only.
- Azure: the container is private (`allow_nested_items_to_be_public = false`); exposure is
  through the VM identity only. No SSH rule; the required admin key is generated and unused.
- Scenario 02: the container instance accepts traffic only from the ALB, the deploy role
  trusts only the main branch of this repo, and the Datadog API key is injected from
  Secrets Manager rather than as a plain task definition env var.

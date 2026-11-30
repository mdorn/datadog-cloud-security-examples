# Which cloud's Terraform to drive: make plan CLOUD=azure   (default aws)
CLOUD ?= aws
TF := terraform -chdir=infra/$(CLOUD)/terraform

# Targets that only exist for AWS (SSM shell, Agentless on-demand scan, ECS pipeline vars).
define require_aws
	@[ "$(CLOUD)" = "aws" ] || { echo "make $@ is AWS-only (CLOUD=$(CLOUD))."; exit 1; }
endef

# Datadog source code integration: the last commit that changed app/ (not HEAD), so the EC2
# instance is only replaced when the app changes. Replacing it on every commit resets its
# findings and keeps attack paths from forming. Push that commit so Datadog can resolve it.
export TF_VAR_git_commit_sha := $(shell git log -1 --format=%H -- app 2>/dev/null)

.PHONY: init fmt validate plan apply destroy output shell scan data app-local gh-vars traffic azure-state

init:
	$(TF) init

fmt:
	$(TF) fmt -recursive

validate: fmt
	$(TF) validate

plan:
	$(TF) plan

apply:
	$(TF) apply

destroy:
	$(TF) destroy

output:
	$(TF) output

# AWS: interactive SSM session. Azure has no SSH, so this runs one command through
# az vm run-command:  make shell CLOUD=azure CMD="docker ps"
CMD ?= docker ps; systemctl is-active datadog-agent
shell:
ifeq ($(CLOUD),azure)
	eval "$$($(TF) output -raw run_command) --scripts '$(CMD)' --query 'value[0].message' -o tsv"
else
	$(require_aws)
	eval "$$($(TF) output -raw ssm_command)"
endif

scan:
	$(require_aws)
	./scripts/trigger_scan.sh

# Azure, once: create the Terraform state backend (resource group, storage account, container).
azure-state:
	./scripts/azure_bootstrap_state.sh

data:
	python3 scripts/generate_fake_ssns.py > data/customer_records.txt
	python3 scripts/generate_fake_ssns.py --csv > data/customer_records.csv

app-local:
	docker build -t todo-lab app && docker run --rm -p 8080:5000 todo-lab

# Scenario 02: set the GitHub repo variables the ECS workflow needs from terraform outputs.
# Secrets are separate (prompted, never echoed): gh secret set DD_API_KEY; gh secret set DD_APP_KEY
gh-vars:
	$(require_aws)
	@$(TF) output -raw ecs_cluster_name >/dev/null 2>&1 || { \
	  echo "Scenario 02 isn't deployed (no ECS outputs in state)."; \
	  echo "Set enable_ecs = true in infra/aws/terraform/terraform.tfvars, then make plan && make apply."; \
	  exit 1; }
	gh variable set AWS_ROLE_ARN       --body "$$($(TF) output -raw github_actions_role_arn)"
	gh variable set AWS_REGION         --body "$$($(TF) output -raw region)"
	gh variable set ECR_REPOSITORY     --body "$$($(TF) output -raw ecr_repository_name)"
	gh variable set ECS_CLUSTER        --body "$$($(TF) output -raw ecs_cluster_name)"
	gh variable set ECS_SERVICE        --body "$$($(TF) output -raw ecs_service_name)"
	gh variable set ECS_TASK_FAMILY    --body "$$($(TF) output -raw ecs_task_family)"
	gh variable set ECS_CONTAINER_NAME --body "$$($(TF) output -raw ecs_container_name)"
	gh variable set DD_SITE            --body "$$($(TF) output -raw datadog_site)"

# Demo traffic: legit requests, then read-only SQL injection payloads against /search.
# Hits every deployed app (EC2, ECS, Azure) from terraform outputs.
# Example: make traffic ARGS="--target azure --rounds 3"
traffic:
	python3 scripts/generate_traffic.py $(ARGS)

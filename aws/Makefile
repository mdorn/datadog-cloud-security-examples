TF := terraform -chdir=terraform

# Datadog source code integration: deploy metadata for the commit you are on.
# Commit and push first, or Datadog cannot resolve the SHA.
export TF_VAR_git_commit_sha := $(shell git rev-parse HEAD 2>/dev/null)

.PHONY: init fmt validate plan apply destroy output shell scan data app-local gh-vars traffic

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

shell:
	eval "$$($(TF) output -raw ssm_command)"

scan:
	./scripts/trigger_scan.sh

data:
	python3 scripts/generate_fake_ssns.py > data/customer_records.txt

app-local:
	docker build -t todo-lab app && docker run --rm -p 8080:5000 todo-lab

# Scenario 02: set the GitHub repo variables the ECS workflow needs from terraform outputs.
# Secrets are separate (prompted, never echoed): gh secret set DD_API_KEY; gh secret set DD_APP_KEY
gh-vars:
	@$(TF) output -raw ecs_cluster_name >/dev/null 2>&1 || { \
	  echo "Scenario 02 isn't deployed (no ECS outputs in state)."; \
	  echo "Set enable_ecs = true in terraform/terraform.tfvars, then make plan && make apply."; \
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
# Hits the EC2 and ECS apps from terraform outputs. Example: make traffic ARGS="--target ecs --rounds 3"
traffic:
	python3 scripts/generate_traffic.py $(ARGS)

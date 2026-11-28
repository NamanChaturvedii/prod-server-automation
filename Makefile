# Production Server Automation - one-command lifecycle
.RECIPEPREFIX = >
SHELL := /bin/bash

TF_P  := terraform -chdir=terraform/persistent
TF_S  := terraform -chdir=terraform/server
ANS   := cd ansible &&
MY_IP := $(shell curl -s https://checkip.amazonaws.com)
EIP   := $(shell terraform -chdir=terraform/persistent output -raw eip_public_ip 2>/dev/null)
AUTO  ?= 0

define confirm
if [ "$(AUTO)" != "1" ]; then read -p "Apply this plan? [y/N] " a; case "$$a" in y|Y|yes|YES) ;; *) echo "Aborted."; exit 1;; esac; fi
endef

.PHONY: help plan up infra configure restore-if-empty down backup status ssh stop start

help:  ## Show targets
> @grep -E '^[a-z-]+:.*##' Makefile | awk -F':.*## ' '{printf "  make %-18s %s\n", $$1, $$2}'

plan:  ## Plan the server layer (with your current IP)
> $(TF_S) init -input=false >/dev/null
> $(TF_S) plan -var="my_ip=$(MY_IP)"

up: infra configure restore-if-empty status  ## Build everything: Terraform -> Ansible -> restore -> health check

infra:  ## Terraform server layer (shows plan, asks before apply)
> $(TF_S) init -input=false >/dev/null
> $(TF_S) plan -var="my_ip=$(MY_IP)" -out=server.tfplan
> @if $(TF_S) show -no-color server.tfplan | grep -qE "will be destroyed|must be replaced"; then echo "WARNING: plan DESTROYS or REPLACES resources - read it carefully"; fi
> @$(confirm)
> $(TF_S) apply server.tfplan

configure:  ## Ansible: wait for server, then run the full playbook
> ssh-keygen -R $(EIP) >/dev/null 2>&1 || true
> rm -rf ~/.ansible/cp/*
> $(ANS) ansible prod -m wait_for_connection -a "timeout=300"
> $(ANS) ansible prod -b -m shell -a "cloud-init status --wait || true"
> $(ANS) ansible-playbook site.yml

restore-if-empty:  ## Restore MongoDB from S3 only if the DB is empty
> $(ANS) ansible-playbook restore.yml -e only_if_empty=true

backup:  ## Fresh MongoDB backup + Uptime Kuma snapshot to S3
> $(ANS) ansible-playbook backup.yml

down: $(if $(filter 1,$(SKIP_BACKUP)),,backup)  ## Backup, then destroy the server layer (persistent layer kept)
> $(TF_S) init -input=false >/dev/null
> $(TF_S) plan -destroy -var="my_ip=$(MY_IP)" -out=destroy.tfplan
> @echo "WARNING: this DESTROYS the server layer (EC2, SG, IAM role, key pair, EIP association)."
> @echo "         Kept: Elastic IP, S3 backups, ECR images, Terraform state."
> @$(confirm)
> $(TF_S) apply destroy.tfplan

status:  ## HTTP health of all public endpoints
> @for u in https://portfolio.apps.namanchat.online/health https://kundali.apps.namanchat.online/ https://status.apps.namanchat.online/; do \
    printf "%-50s " $$u; curl -s -o /dev/null -w "%{http_code}\n" --max-time 10 $$u || true; done

ssh:  ## SSH into the server
> ssh -i ~/.ssh/prod-server ubuntu@$(EIP)

stop:  ## Stop the instance (save cost, keeps everything)
> aws ec2 stop-instances --instance-ids $$($(TF_S) output -raw instance_id)

start:  ## Start the instance again
> aws ec2 start-instances --instance-ids $$($(TF_S) output -raw instance_id)

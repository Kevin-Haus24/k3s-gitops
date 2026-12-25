SHELL := /bin/bash
export KUBECONFIG := $(CURDIR)/ansible/kubeconfig

INFRA := cd terraform/infra && source ../env.sh

.PHONY: help init plan infra cluster status up down

help: ## Показать список команд
	@grep -E '^[a-z]+:.*##' Makefile | sed 's/:.*## /\t/' | expand -t 12

init: ## Подключить state и скачать провайдеры
	$(INFRA) && terraform init -backend-config="bucket=$$(terraform -chdir=../bootstrap output -raw bucket)"

plan: ## Показать, что изменится в облаке
	$(INFRA) && terraform plan

infra: ## Создать машины и список для Ansible
	$(INFRA) && terraform apply && terraform output -raw ansible_inventory > ../../ansible/inventory.ini

cluster: ## Дождаться машин и поставить k3s
	cd ansible && ansible all -m wait_for_connection -a "timeout=180" && ansible-playbook site.yml

status: ## Показать узлы кластера
	kubectl get nodes

up: infra cluster status ## Поднять всё с нуля

down: ## Удалить машины, сеть и DNS-записи
	$(INFRA) && terraform destroy

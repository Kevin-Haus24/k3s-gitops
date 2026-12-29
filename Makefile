SHELL := /bin/bash
export KUBECONFIG := $(CURDIR)/ansible/kubeconfig

INFRA := cd terraform/infra && source ../env.sh

CERT := cd terraform/cert && source ../env.sh

.PHONY: help init plan cert infra cluster status argocd grafana up down

help: ## Показать список команд
	@grep -E '^[a-z]+:.*##' Makefile | sed 's/:.*## /\t/' | expand -t 12

init: ## Подключить state и скачать провайдеры
	$(INFRA) && terraform init -backend-config="bucket=$$(terraform -chdir=../bootstrap output -raw bucket)"
	$(CERT) && terraform init -backend-config="bucket=$$(terraform -chdir=../bootstrap output -raw bucket)"

plan: ## Показать, что изменится в облаке
	$(INFRA) && terraform plan

cert: ## Выпустить или продлить сертификат сайта
	$(CERT) && terraform apply && umask 077 && \
	terraform output -raw certificate > ../../ansible/.tls.crt && \
	terraform output -raw private_key > ../../ansible/.tls.key

infra: ## Создать машины и список для Ansible
	$(INFRA) && terraform apply && terraform output -raw ansible_inventory > ../../ansible/inventory.ini

cluster: ## Дождаться машин и поставить k3s
	cd ansible && ansible all -m wait_for_connection -a "timeout=180" && ansible-playbook site.yml

status: ## Показать узлы кластера
	kubectl get nodes

argocd: ## Открыть панель Argo CD, выход Ctrl+C
	@PASS=$$(kubectl -n argocd get secret argocd-initial-admin-secret -o go-template='{{.data.password | base64decode}}') && echo "Логин: admin  Пароль: $$PASS"
	@(sleep 3; explorer.exe https://localhost:8080) >/dev/null 2>&1 &
	kubectl -n argocd port-forward svc/argocd-server 8080:443

grafana: ## Открыть графики Grafana, выход Ctrl+C
	@echo "Логин: admin  Пароль: $$(cat ansible/.grafana_password)"
	@(sleep 3; explorer.exe http://localhost:3000) >/dev/null 2>&1 &
	kubectl -n monitoring port-forward svc/monitoring-grafana 3000:80

up: cert infra cluster status ## Поднять всё с нуля

down: ## Удалить машины, сеть и DNS-записи
	$(INFRA) && terraform destroy

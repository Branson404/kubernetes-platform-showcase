# Local platform demo. Needs docker, kind, kubectl and helm. Run `make help`.
CLUSTER   ?= platform
NAMESPACE ?= demo
RELEASE   ?= bluegreen-demo
COLOR     ?= green
# deploy keeps whatever colour is live; the first install starts on blue
ACTIVE    ?= $(shell kubectl -n $(NAMESPACE) get svc $(RELEASE) -o jsonpath='{.spec.selector.color}' 2>/dev/null || echo blue)
export CLUSTER NAMESPACE RELEASE

.DEFAULT_GOAL := help
.PHONY: help up down deploy switch smoke status open monitoring dashboards logging app lint template

help: ## List the targets
	@grep -E '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "} {printf "  %-12s %s\n", $$1, $$2}'

up: ## Create the kind cluster
	./scripts/kind-up.sh

down: ## Delete the kind cluster (everything in it is lost)
	./scripts/kind-down.sh

deploy: ## Install or upgrade the blue-green demo (live colour stays as it is)
	helm upgrade --install $(RELEASE) charts/bluegreen-demo -n $(NAMESPACE) --create-namespace --set activeColor=$(ACTIVE) --wait

switch: ## Send live traffic to COLOR=blue|green (roll back by switching again)
	./scripts/switch.sh $(COLOR)

smoke: ## Check both colours are available and the live Service has endpoints
	./scripts/smoke.sh

status: ## Show the demo's Deployments, Services and live colour
	kubectl -n $(NAMESPACE) get deploy,svc -l app.kubernetes.io/instance=$(RELEASE) -L color

open: ## Port-forward the live app on :8080 and the preview on :8081
	@echo "live http://localhost:8080  preview http://localhost:8081  (Ctrl-C to stop)"
	@kubectl -n $(NAMESPACE) port-forward svc/$(RELEASE) 8080:80 & \
	kubectl -n $(NAMESPACE) port-forward svc/$(RELEASE)-preview 8081:80; kill %1

monitoring: ## Install kube-prometheus-stack (needs the grafana-smtp Secret, see docs/secrets.md)
	helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
	helm repo update
	kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
	helm upgrade --install monitoring prometheus-community/kube-prometheus-stack -n monitoring -f prometheus-grafana/custom-kube-prometheus-stack.yaml --wait

dashboards: ## Load the sample-app Grafana dashboard
	kubectl apply -k prometheus-grafana/dashboards

logging: ## Install Elasticsearch, Kibana and Filebeat
	helm repo add elastic https://helm.elastic.co
	helm repo update
	kubectl create namespace elk --dry-run=client -o yaml | kubectl apply -f -
	kubectl apply -f elk/elasticsearch-s3-credentials.example.yaml
	helm upgrade --install elasticsearch elastic/elasticsearch -n elk -f elk/es-values.yaml --wait
	helm upgrade --install kibana elastic/kibana -n elk -f elk/kibana-values.yaml
	helm upgrade --install filebeat elastic/filebeat -n elk -f elk/filebeat-values.yaml

app: ## Build the two sample services and load them into kind
	docker build -t service-a:local prometheus-grafana/app/application/service-a
	docker build -t service-b:local prometheus-grafana/app/application/service-b
	kind load docker-image service-a:local service-b:local --name $(CLUSTER)
	kubectl create namespace dev --dry-run=client -o yaml | kubectl apply -f -
	kubectl apply -k prometheus-grafana/app/kubernetes-manifest

lint: ## Lint the chart and render it for both colours
	helm lint charts/bluegreen-demo
	helm lint charts/bluegreen-demo --set activeColor=green

template: ## Render the chart to stdout (pipe to kubeconform)
	helm template $(RELEASE) charts/bluegreen-demo -n $(NAMESPACE)

# Local platform demo. Needs docker, kind, kubectl and helm. Run `make help`.
# One cluster name drives everything: the kind cluster and the kubectl and helm contexts (kind-$(CLUSTER)).
CLUSTER   ?= platform
NAMESPACE ?= demo
RELEASE   ?= bluegreen-demo
COLOR     ?= green
CONTEXT   := kind-$(CLUSTER)
KUBECTL   := kubectl --context $(CONTEXT)
HELM      := helm --kube-context $(CONTEXT)
# Pinned versions of the third-party charts
ELASTIC_CHART_VERSION := 8.5.1
PROM_CHART_VERSION    := 94.2.1
# deploy keeps whatever colour is live; the first install starts on blue
ACTIVE    ?= $(shell $(KUBECTL) -n $(NAMESPACE) get svc $(RELEASE) -o jsonpath='{.spec.selector.color}' 2>/dev/null || echo blue)
# Optional extras: make logging S3=1, make monitoring SMTP=1
S3_VALUES   := $(if $(filter 1,$(S3)),-f elk/es-values-s3.yaml)
SMTP_VALUES := $(if $(filter 1,$(SMTP)),-f prometheus-grafana/grafana-smtp-values.yaml)
export CLUSTER NAMESPACE RELEASE

.DEFAULT_GOAL := help
.PHONY: help up down deploy switch smoke status open monitoring dashboards alerts logging app lint template

help: ## List the targets
	@grep -E '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "} {printf "  %-12s %s\n", $$1, $$2}'

up: ## Create the kind cluster
	./scripts/kind-up.sh

down: ## Delete the kind cluster (everything in it is lost)
	./scripts/kind-down.sh

deploy: ## Install or upgrade the blue-green demo (live colour and earlier --set values are kept)
	$(HELM) upgrade --install $(RELEASE) charts/bluegreen-demo -n $(NAMESPACE) --create-namespace --reuse-values --set activeColor=$(ACTIVE) --wait

switch: ## Send live traffic to COLOR=blue|green (roll back by switching again)
	./scripts/switch.sh $(COLOR)

smoke: ## Check both colours are available, live and preview differ, both Services have endpoints
	./scripts/smoke.sh

status: ## Show the demo's Deployments, Services and live colour
	$(KUBECTL) -n $(NAMESPACE) get deploy,svc -l app.kubernetes.io/instance=$(RELEASE) -L color

open: ## Port-forward the live app on :8080 and the preview on :8081 (restart it after each switch)
	@echo "live http://localhost:8080  preview http://localhost:8081  (Ctrl-C to stop; run again after a switch)"
	@$(KUBECTL) -n $(NAMESPACE) port-forward svc/$(RELEASE) 8080:80 & \
	$(KUBECTL) -n $(NAMESPACE) port-forward svc/$(RELEASE)-preview 8081:80; kill %1

monitoring: ## Install kube-prometheus-stack (add SMTP=1 for Grafana e-mail, see docs/secrets.md)
	$(HELM) repo add prometheus-community https://prometheus-community.github.io/helm-charts
	$(HELM) repo update
	$(KUBECTL) create namespace monitoring --dry-run=client -o yaml | $(KUBECTL) apply -f -
	@if [ "$(SMTP)" = "1" ]; then $(KUBECTL) -n monitoring get secret grafana-smtp >/dev/null 2>&1 || { echo "SMTP=1 needs the Secret grafana-smtp in namespace monitoring, see docs/secrets.md" >&2; exit 1; }; fi
	$(HELM) upgrade --install monitoring prometheus-community/kube-prometheus-stack --version $(PROM_CHART_VERSION) -n monitoring -f prometheus-grafana/custom-kube-prometheus-stack.yaml $(SMTP_VALUES) --wait

dashboards: ## Load the sample-app Grafana dashboard
	$(KUBECTL) apply -k prometheus-grafana/dashboards

alerts: ## Apply alert rules, ServiceMonitor and Alertmanager route (after monitoring and app; needs the mail-pass Secret)
	$(KUBECTL) apply -k prometheus-grafana/app/alert

logging: ## Install Elasticsearch, Kibana and Filebeat (add S3=1 for the S3 snapshot repository)
	$(HELM) repo add elastic https://helm.elastic.co
	$(HELM) repo update
	$(KUBECTL) create namespace elk --dry-run=client -o yaml | $(KUBECTL) apply -f -
	@if [ "$(S3)" = "1" ]; then $(KUBECTL) -n elk get secret elasticsearch-s3-credentials >/dev/null 2>&1 || { echo "S3=1 needs the Secret elasticsearch-s3-credentials in namespace elk, see docs/secrets.md" >&2; exit 1; }; fi
	$(HELM) upgrade --install elasticsearch elastic/elasticsearch --version $(ELASTIC_CHART_VERSION) -n elk -f elk/es-values.yaml $(S3_VALUES) --wait
	$(HELM) upgrade --install kibana elastic/kibana --version $(ELASTIC_CHART_VERSION) -n elk -f elk/kibana-values.yaml
	$(HELM) upgrade --install filebeat elastic/filebeat --version $(ELASTIC_CHART_VERSION) -n elk -f elk/filebeat-values.yaml

app: ## Build the two sample services and load them into kind
	docker build -t service-a:local prometheus-grafana/app/application/service-a
	docker build -t service-b:local prometheus-grafana/app/application/service-b
	kind load docker-image service-a:local service-b:local --name $(CLUSTER)
	$(KUBECTL) create namespace dev --dry-run=client -o yaml | $(KUBECTL) apply -f -
	$(KUBECTL) apply -k prometheus-grafana/app/kubernetes-manifest

lint: ## Lint the chart and render it for both colours
	helm lint charts/bluegreen-demo
	helm lint charts/bluegreen-demo --set activeColor=green

template: ## Render the chart to stdout (pipe to kubeconform)
	helm template $(RELEASE) charts/bluegreen-demo -n $(NAMESPACE)

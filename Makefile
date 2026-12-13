VERSION ?= v1
IMAGE = ghcr.io/cyrus450/devops-pbl
KUBECTL = kubectl --context kind-release-demo
.PHONY: deps images render setup watch status verify ui

deps:
	python3 -m venv .venv
	.venv/bin/pip install ansible-core==2.19.15

images:
	docker build --build-arg VERSION=v1 -t $(IMAGE):v1 app
	docker build --build-arg VERSION=v2 -t $(IMAGE):v2 app

render:
	.venv/bin/ansible-playbook -i localhost, ansible/render.yml -e release=$(VERSION)

setup: images
	bash scripts/setup.sh

watch:
	$(KUBECTL) -n demo get pods -w

status:
	$(KUBECTL) -n argocd get application release-demo
	$(KUBECTL) -n demo get deployment,svc,pods

verify:
	bash scripts/verify.sh $(VERSION)

ui:
	$(KUBECTL) -n argocd port-forward svc/argocd-server 8081:443

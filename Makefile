.PHONY: build test lint up down clean local-up local-down help
help:
	@echo "targets: build test lint up down clean local-up local-down"
build:
	terraform -chdir=infra init -backend=false && terraform -chdir=infra validate
test:
	terraform -chdir=infra fmt -check -recursive && for c in charts/*/; do if [ -d "$$c" ]; then helm lint "$$c"; fi; done
lint:
	terraform -chdir=infra fmt -check -recursive
up:
	docker compose up -d --build
down:
	docker compose down -v
clean:
	rm -rf infra/.terraform
local-up:
	bash local/bootstrap.sh
local-down:
	kind delete cluster --name gitops-local

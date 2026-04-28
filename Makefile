# =============================================================================
# Makefile — Build, Test, and Manage the Terraform Toolbox Container
# =============================================================================
# Usage:
#   make build       Build the Docker image locally
#   make test        Verify all tools are installed and working
#   make push        Push the image to Docker Hub
#   make scan        Scan the image for vulnerabilities (requires Trivy)
#   make shell       Start an interactive shell in the container
#   make clean       Remove local Docker image
#   make help        Show this help message
# =============================================================================

# Configuration — override these with environment variables if needed
IMAGE_NAME   ?= terraform-aws-toolbox
IMAGE_TAG    ?= latest
DOCKER_REPO  ?= your-dockerhub-username

# Fully qualified image reference
FULL_IMAGE   := $(DOCKER_REPO)/$(IMAGE_NAME):$(IMAGE_TAG)

# Default target
.DEFAULT_GOAL := help

# =============================================================================
# Targets
# =============================================================================

.PHONY: build test push scan shell clean help

## build: Build the Docker image locally
build:
	docker build -t $(FULL_IMAGE) .

## test: Run tool version checks inside the container
test:
	@echo "=== Verifying tools in container ==="
	docker run --rm $(FULL_IMAGE) terraform --version
	docker run --rm $(FULL_IMAGE) aws --version
	docker run --rm $(FULL_IMAGE) tflint --version
	docker run --rm $(FULL_IMAGE) git --version
	docker run --rm $(FULL_IMAGE) jq --version
	@echo "=== All tools verified ==="

## push: Push the image to Docker Hub
push:
	docker push $(FULL_IMAGE)

## scan: Scan the image for CVEs using Trivy
scan:
	trivy image --severity HIGH,CRITICAL $(FULL_IMAGE)

## shell: Open an interactive bash shell in the container
shell:
	docker run --rm -it \
		-v $(CURDIR):/workspace \
		-w /workspace \
		$(FULL_IMAGE) \
		/bin/bash

## clean: Remove the local Docker image
clean:
	docker rmi $(FULL_IMAGE) 2>/dev/null || true

## help: Show available targets
help:
	@echo "Available targets:"
	@echo ""
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/## /  /'
	@echo ""
	@echo "Configuration:"
	@echo "  IMAGE_NAME   = $(IMAGE_NAME)"
	@echo "  IMAGE_TAG    = $(IMAGE_TAG)"
	@echo "  DOCKER_REPO  = $(DOCKER_REPO)"
	@echo "  FULL_IMAGE   = $(FULL_IMAGE)"

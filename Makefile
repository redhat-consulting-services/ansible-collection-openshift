COLLECTION_SOURCE_PATH ?= .
COLLECTION_BUILD_DIR = ./collections

CONTAINER_RUNTIME ?= podman

OPENSHIFT_VERSION ?= 5.0.3
OPENSHIFT_PAYLOAD_ARCH ?=amd64
EE_VERSION ?= 0.0.0-rc.0
EE_TAG ?= example.com/redhat/ee-openshift:v${EE_VERSION}

.PHONY: help copy-dev-files copy-prod-files build-collection build-ee all

.DEFAULT_GOAL := help

copy-dev-files: ## copy development files into place
	cp ee-requirements.yml ee-requirements.bkp.yml
	cp ee-requirements.dev.yml ee-requirements.yml

	cp execution-environment.yml execution-environment.bkp.yml
	cp execution-environment.dev.yml execution-environment.yml

copy-prod-files: ## restore the production files
	mv ee-requirements.bkp.yml ee-requirements.yml
	mv execution-environment.bkp.yml execution-environment.yml

build-collection: ## build the Ansible collection
	yq -i '.version = "${EE_VERSION}"' galaxy.yml
	ansible-galaxy collection build ${COLLECTION_SOURCE_PATH} \
		--output-path ${COLLECTION_BUILD_DIR} \
		--force

build-ee: ## build the OpenShift execution environment container image
	ansible-builder build \
		--tag ${EE_TAG} \
		--container-runtime ${CONTAINER_RUNTIME} \
		--build-arg OPENSHIFT_VERSION=${OPENSHIFT_VERSION} \
		--build-arg OPENSHIFT_PAYLOAD_ARCH=${OPENSHIFT_PAYLOAD_ARCH} \
	        --prune-images \
		--squash all \
		--context .

all: ## build everything (dev files, collection, EE, restore prod files)
	@set -e; \
	trap '$(MAKE) copy-prod-files' EXIT; \
	$(MAKE) copy-dev-files; \
	$(MAKE) build-collection; \
	$(MAKE) build-ee
	
help: ## show this help
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z0-9._-]+:.*?## / {printf "\033[1m\033[36m%-20s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

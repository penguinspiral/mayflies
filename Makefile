include _shared/checks.mk
include _shared/targets/*.mk

REPO_ROOT := $(dir $(abspath $(firstword $(MAKEFILE_LIST))))

# Project specific build container, ref: oci/Containerfile
OCI_REGISTRY := docker.io/penguinspiral
OCI_IMG      := mayflies
# trixie-20261027
OCI_SHA256   := d88a1c0f0df930ba589241a7b5437b072066a6408635928903f432f6e1c0c72b
OCI_URI      := $(OCI_REGISTRY)/$(OCI_IMG)@sha256:$(OCI_SHA256)

# Mandatory parameters
HOSTNAME ?=
TARGET   ?=

BUILD_HOSTNAME          := $(HOSTNAME)
BUILD_TARGET            := $(TARGET)
BUILD_HOSTNAME_DIR      := $(REPO_ROOT)/host/$(BUILD_HOSTNAME)
BUILD_HOSTNAME_ENV_FILE := $(BUILD_HOSTNAME_DIR)/host.env
BUILD_TARGET_DIR        := $(BUILD_HOSTNAME_DIR)/$(BUILD_TARGET)
BUILD_TARGET_ENV_FILE   := $(BUILD_TARGET_DIR)/target.env

# "Special" targets (suffixed with '-cluster') source cluster configuration
BUILD_TARGET_CLUSTER_SUFFIX := -cluster
BUILD_TARGET_IS_CLUSTER     := $(filter %$(BUILD_TARGET_CLUSTER_SUFFIX),$(BUILD_TARGET))
BUILD_CLUSTER_DIR           := $(REPO_ROOT)/cluster/$(BUILD_TARGET)
BUILD_CLUSTER_ENV_FILE      := $(BUILD_CLUSTER_DIR)/cluster.env

# Handle case whereby host and/or target is not managed in Git currently
# Supports explicit override at build-time
BUILD_TARGET_COMMIT_SHA_CMD := $(shell git log --max-count=1 --pretty=format:"%h" -- $(BUILD_TARGET_DIR))
BUILD_TARGET_COMMIT_SHA     ?= $(if $(BUILD_TARGET_COMMIT_SHA_CMD),$(BUILD_TARGET_COMMIT_SHA_CMD),untracked)

# Container engine (CRI) autodetect
ifneq (,$(shell command -v podman 2>/dev/null))
    CRI_BINARY ?= podman
endif
ifneq (,$(shell command -v docker 2>/dev/null))
    CRI_BINARY ?= docker
endif
ifndef CRI_BINARY
    $(error "Error: Supported container engine binaries 'podman', 'docker' not found. Exiting.")
endif

# Container engine (CRI) agnostic defaults
CRI_CMD         := run
CRI_CWD_VOLUME  := $(BUILD_TARGET_DIR):/app/$(BUILD_TARGET):rw
CRI_CONF_VOLUME := $(BUILD_TARGET_DIR)/auto:/app/$(BUILD_TARGET)/auto:ro
CRI_GIT_VOLUME  := $(REPO_ROOT):/repo/:ro
CRI_OPTS := --rm \
            --user root \
            --volume $(CRI_CWD_VOLUME) \
            --volume $(CRI_CONF_VOLUME) \
            --volume $(CRI_GIT_VOLUME) \
            --workdir /app/$(BUILD_TARGET) \
            --env MAYFLIES_HOSTNAME=$(BUILD_HOSTNAME) \
            --env MAYFLIES_TARGET=$(BUILD_TARGET) \
            --env MAYFLIES_TARGET_COMMIT_HASH=$(BUILD_TARGET_COMMIT_SHA)
ifneq (,$(wildcard $(BUILD_HOSTNAME_ENV_FILE)))
    CRI_OPTS += --env-file $(BUILD_HOSTNAME_ENV_FILE)
endif
ifneq (,$(and $(BUILD_TARGET_IS_CLUSTER),$(wildcard $(BUILD_CLUSTER_ENV_FILE))))
    CRI_OPTS += --env-file $(BUILD_CLUSTER_ENV_FILE)
endif
ifneq (,$(wildcard $(BUILD_TARGET_ENV_FILE)))
    CRI_OPTS += --env-file $(BUILD_TARGET_ENV_FILE)
endif

# Dynamic, CRI-dependent options
ifeq ($(CRI_BINARY),docker)
    build: private CRI_OPTS += --security-opt apparmor=unconfined
endif

# Makefile target-specific options ('private' prevents variable inheritance)
build: private CRI_OPTS += --cap-add SYS_ADMIN
enter: private CRI_OPTS += --cap-add SYS_ADMIN \
                           --interactive \
                           --tty

LB_BINARY := /usr/bin/lb

.PHONY: config build clean distclean enter help

.DEFAULT_GOAL := help

ifneq ($(MAKECMDGOALS),help)
    $(call check_defined, BUILD_HOSTNAME, "Missing host! Exiting.")
    $(call check_defined, BUILD_TARGET, "Missing target! Exiting.")
    $(call check_path, $(BUILD_HOSTNAME_DIR), "Missing host! Exiting.")
    $(call check_path, $(BUILD_TARGET_DIR), "Missing target! Exiting.")
    ifneq (,$(BUILD_TARGET_IS_CLUSTER))
        $(call check_path, $(BUILD_CLUSTER_DIR), "Missing cluster! Exiting.")
    endif
endif

config:        ## Render build-time configurations
	$(CRI_BINARY) $(CRI_CMD) $(CRI_OPTS) $(OCI_URI) $(LB_BINARY) $@

build: config  ## Build specified host target
	$(CRI_BINARY) $(CRI_CMD) $(CRI_OPTS) $(OCI_URI) $(LB_BINARY) $@

clean:         ## Remove build artifacts for a target
	$(CRI_BINARY) $(CRI_CMD) $(CRI_OPTS) $(OCI_URI) $(LB_BINARY) $@

distclean:     ## Remove build artifacts & cache for a target
	$(CRI_BINARY) $(CRI_CMD) $(CRI_OPTS) $(OCI_URI) $(LB_BINARY) clean --purge

enter:         ## Enter an interactive session
	$(CRI_BINARY) $(CRI_CMD) $(CRI_OPTS) $(OCI_URI) /bin/bash

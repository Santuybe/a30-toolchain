VERSION ?= 1
REPO    ?= Santuybe/a30-toolchain
TARBALL ?= a30-toolchain-v$(VERSION).tar.gz
IMAGE   ?= a30-toolchain
OTHER_DEFCONFIG ?= ../userland/configs/a30_defconfig

.PHONY: help toolchain fetch docker shell test check clean
help:
	@echo "make toolchain VERSION=N   build the SDK from source (slow; needs Linux + Buildroot build packages)"
	@echo "make fetch VERSION=N       download the release tarball from github.com/$(REPO)"
	@echo "make docker                build image $(IMAGE) from $(TARBALL) (native host arch)"
	@echo "make docker-multiarch V=N  buildx multi-arch image (needs linux-amd64+arm64 tarballs)"
	@echo "make shell                 enter the container (builds the image if missing)"
	@echo "make test                  compile test inside the container"
	@echo "make check                 compare the defconfig with another one (OTHER_DEFCONFIG=...)"

toolchain:
	VERSION=$(VERSION) bash build.sh

fetch:
	curl -fL --retry 3 -o $(TARBALL) https://github.com/$(REPO)/releases/download/toolchain-v$(VERSION)/$(TARBALL)
	curl -fL --retry 3 -o $(TARBALL).sha256 https://github.com/$(REPO)/releases/download/toolchain-v$(VERSION)/$(TARBALL).sha256
	curl -fL --retry 3 -o a30-toolchain-v$(VERSION).br2.fragment https://github.com/$(REPO)/releases/download/toolchain-v$(VERSION)/a30-toolchain-v$(VERSION).br2.fragment
	sha256sum -c $(TARBALL).sha256

docker:
	@test -f $(TARBALL) || { echo "$(TARBALL) not found: run 'make fetch' or 'make toolchain'"; exit 1; }
	docker build --build-arg TOOLCHAIN_TARBALL=$(TARBALL) --build-arg VERSION=v$(VERSION) -t $(IMAGE) .

# build + push image multi-arch (butuh a30-toolchain-v$(VERSION)-linux-{amd64,arm64}.tar.gz di context)
docker-multiarch:
	@test -f a30-toolchain-v$(VERSION)-linux-amd64.tar.gz || { echo "missing linux-amd64 tarball"; exit 1; }
	@test -f a30-toolchain-v$(VERSION)-linux-arm64.tar.gz || { echo "missing linux-arm64 tarball"; exit 1; }
	docker buildx build --platform linux/amd64,linux/arm64 --build-arg VERSION=v$(VERSION) -t $(IMAGE) .

workspace:
	mkdir -p workspace

shell: workspace
	@docker image inspect $(IMAGE) >/dev/null 2>&1 || $(MAKE) docker
	docker run -it --rm -v "$(CURDIR)/workspace:/root/workspace" $(IMAGE) /bin/bash

test:
	@docker image inspect $(IMAGE) >/dev/null 2>&1 || $(MAKE) docker
	docker run --rm $(IMAGE) /opt/a30-support/test-toolchain.sh /opt/a30-toolchain

check:
	bash support/check-sync.sh $(OTHER_DEFCONFIG)

clean:
	rm -rf .work workspace

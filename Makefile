# xnu-wasm builds the XNU kernel for WebAssembly from source, translates it
# into Go with wasm2go: the Go module github.com/goccy/xnuwasm2go.

# The kernel is Apple's XNU with the wasm64 port of one
# LakoMoor/xnu-unkernel commit (that of its release v0.1.1), whose
# scripts/fetch.sh pins the sources it is built from, and the patches of
# this repository's patches/ on top.
XNU_UNKERNEL_REPO   := https://github.com/LakoMoor/xnu-unkernel.git
XNU_UNKERNEL_COMMIT := 6b422a9973c7a2383d4d1c103158a92406d90b65

# The date the kernel states for its build: the pinned commit's, so that
# the same sources give the same kernel.
export SOURCE_DATE_EPOCH := 1796205126

# The exports the host calls into the kernel: the dead-code roots, and the
# only exports that get a wrapper.
ENTRY_EXPORTS := _start,ret_from_fork

# The Go module the bundle is: module/ holds its go.mod and the files it
# has besides what wasm2go writes. The go command takes no module larger
# than 500 MiB, which make bundle verifies (cmd/modulesize).
MODULE := github.com/goccy/xnuwasm2go

BUILD   := build
# The checkout is inside this module, so its directory's name starts with
# _, which the go command skips.
SOURCE  := $(BUILD)/_xnu-unkernel
KERNEL  := $(SOURCE)/build/kernel/xnu.wasm
INITRD  := $(SOURCE)/build/rootfs.cpio
BUNDLE  := $(BUILD)/xnuwasm2go

# The checkouts scripts/fetch.sh makes that patches/ changes, as
# DIRECTORY-OF-PATCHES:CHECKOUT.
PATCHED := xnu:xnu-src libpthread:tools/libpthread kwemu:unkernel
PATCHES := $(sort $(wildcard patches/*/*.patch))

LINK_TARGETS := linux/amd64 linux/arm64 darwin/amd64 darwin/arm64

.PHONY: all source mig kernel initrd smoke bundle link-check

all: kernel initrd
	$(MAKE) bundle

## source: check out xnu-unkernel at $(XNU_UNKERNEL_COMMIT) into $(SOURCE),
## fetch the sources it pins and apply its patches (scripts/fetch.sh), then
## those of patches/. The checkout is made in $(SOURCE).tmp and renamed
## when it is complete. Nothing here deletes a directory: after a change of
## the commit or of patches/, or a checkout that failed, remove the
## directory yourself.
source:
	@set -eu; \
	if [ ! -e $(SOURCE) ]; then \
		if [ -e $(SOURCE).tmp ]; then \
			echo "$(SOURCE).tmp is left from a checkout that did not finish: remove it" >&2; \
			exit 1; \
		fi; \
		git init -q $(SOURCE).tmp; \
		git -C $(SOURCE).tmp remote add origin $(XNU_UNKERNEL_REPO); \
		git -C $(SOURCE).tmp fetch -q --depth 1 origin $(XNU_UNKERNEL_COMMIT); \
		git -C $(SOURCE).tmp -c advice.detachedHead=false checkout -q --detach FETCH_HEAD; \
		sh $(SOURCE).tmp/scripts/fetch.sh; \
		for pair in $(PATCHED); do \
			git -C $(SOURCE).tmp/$${pair#*:} -c user.name=xnu-wasm -c user.email=xnu-wasm@localhost \
				-c commit.gpgsign=false am -q $(CURDIR)/patches/$${pair%%:*}/*.patch; \
		done; \
		cat $(PATCHES) > $(SOURCE).tmp/.applied-patches; \
		mv $(SOURCE).tmp $(SOURCE); \
	fi; \
	head=$$(git -C $(SOURCE) rev-parse HEAD); \
	if [ "$$head" != $(XNU_UNKERNEL_COMMIT) ]; then \
		echo "$(SOURCE) is a checkout of $$head, not of $(XNU_UNKERNEL_COMMIT)" >&2; \
		exit 1; \
	fi; \
	if ! cat $(PATCHES) | cmp -s - $(SOURCE)/.applied-patches; then \
		echo "$(SOURCE) was made with other patches than those of patches/" >&2; \
		exit 1; \
	fi

## mig: build Apple's interface generator, which the kernel's build runs.
mig: source
	cd $(SOURCE) && sh scripts/build-mig.sh

## kernel: build the guest's processor (kwemu, with its JIT) and the kernel.
## LLVM names the directory of clang and wasm-ld; zig and wasm-opt are
## taken from PATH. CCC_OVERRIDE_OPTIONS adds an option to each run of
## clang: the names of source files in the kernel's messages leave out the
## directory of the checkout, so that the kernel does not depend on it.
kernel: mig
	cd $(SOURCE)/unkernel && zig build -Dkwemu-jit=true
	cd $(SOURCE) && CCC_OVERRIDE_OPTIONS='# +-ffile-prefix-map=$(abspath $(SOURCE))/=' python3 scripts/kbuild.py

## initrd: build the root file system.
initrd: source
	cd $(SOURCE) && python3 scripts/build-userland.py

## smoke: boot the kernel in Node with the root file system and run some
## programs (xnu-unkernel's own test).
smoke:
	cd $(SOURCE) && python3 scripts/smoke-node.py

## bundle: translate the kernel made by make kernel into $(BUNDLE), a Go
## module: the translation, the root file system made by make initrd, the
## digest of the module translated, module/ and THIRD-PARTY.md, the notices
## of what the bundle carries.
## -memory64-instance-limit has each machine compare the kernel's memory
## accesses with its own memory size, so that it reserves only that much
## address space plus the guard, rather than the maximum the kernel declares.
## It takes about 12 GB of memory. $(BUNDLE) must not exist yet: nothing
## here deletes a directory, so remove an old one yourself.
bundle:
	mkdir $(BUNDLE)
	go tool wasm2go -i $(KERNEL) -pkg xnuwasm2go -import $(MODULE) -out-dir $(BUNDLE) \
		-entry-exports $(ENTRY_EXPORTS) -step-budget -memory64-instance-limit
	cp $(INITRD) $(BUNDLE)/initrd.cpio
	shasum -a 256 $(KERNEL) | cut -d ' ' -f 1 | tr -d '\n' > $(BUNDLE)/kernel.sha256
	cp module/go.mod module/bundle.go module/COPYING module/APPLE_LICENSE THIRD-PARTY.md $(BUNDLE)/
	go run ./cmd/modulesize -dir $(BUNDLE)

## link-check: link a program that uses the bundle for each of
## $(LINK_TARGETS), on the Go the bundle's go.mod declares, the oldest its
## users may have. The program is written to a new temporary directory,
## left for the system to clean up.
link-check:
	@set -eu; \
	tmp=$$(mktemp -d); \
	echo "link check in $$tmp"; \
	gover=$$(awk '$$1 == "go" {print $$2}' $(BUNDLE)/go.mod); \
	export GOTOOLCHAIN=go$$gover; \
	go version; \
	printf 'module linkcheck\n\ngo %s\n\nrequire %s v0.0.0\n\nreplace %s => %s\n' \
		"$$gover" $(MODULE) $(MODULE) $(abspath $(BUNDLE)) > "$$tmp/go.mod"; \
	printf 'package main\n\nimport (\n\t"fmt"\n\n\t"%s"\n)\n\nfunc main() {\n\tfmt.Println(xnuwasm2go.KernelDigest, xnuwasm2go.NewWithWASIReserve != nil, len(xnuwasm2go.Initrd))\n}\n' \
		$(MODULE) > "$$tmp/main.go"; \
	for target in $(LINK_TARGETS); do \
		echo "==> link $$target"; \
		(cd "$$tmp" && GOOS=$${target%/*} GOARCH=$${target#*/} CGO_ENABLED=0 go build -o /dev/null .); \
	done

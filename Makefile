# xnu-wasm builds the XNU kernel for WebAssembly from source, translates it
# into Go with wasm2go. release.yml publishes the kernel and its translation,
# the Go module github.com/goccy/xnuwasm2go, with build-provenance
# attestations.

# The kernel is Apple's XNU with the wasm64 port of one
# LakoMoor/xnu-unkernel commit (that of its release v0.1.1), whose
# scripts/fetch.sh pins the sources it is built from, and the patches of
# this repository's patches/ on top.
XNU_UNKERNEL_REPO   := https://github.com/LakoMoor/xnu-unkernel.git
XNU_UNKERNEL_COMMIT := 6b422a9973c7a2383d4d1c103158a92406d90b65

# The implementation of corecrypto that takes the place of Apple's
# (scripts/prepare-xnu.sh).
CORECRYPTO_REPO   := https://github.com/Vali0004/corecrypto.git
CORECRYPTO_COMMIT := 4188956490b8a85cf5163ffc22c0e58b12f519b5

# The archive of ncurses that xnu-unkernel's scripts/build-userland.py names.
NCURSES := ncurses-6.5.tar.gz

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
# The notices of what the kernel was compiled from, beside it.
NOTICES := $(dir $(KERNEL))NOTICES
INITRD  := $(SOURCE)/build/rootfs.cpio
# Where make initrd unpacks the sources of the root file system's programs.
PORTS   := $(SOURCE)/build/guest-ports
BUNDLE  := $(BUILD)/xnuwasm2go
RELEASE := $(BUILD)/release

# The checkouts patches/ changes, as DIRECTORY-OF-PATCHES:CHECKOUT.
PATCHED := corecrypto:corecrypto xnu:xnu-src libpthread:tools/libpthread
# All that this repository changes in the sources.
PATCHES := $(sort $(wildcard patches/*/*.patch)) scripts/prepare-xnu.sh $(sort $(wildcard corecrypto/*.c))

LINK_TARGETS := linux/amd64 linux/arm64 darwin/amd64 darwin/arm64

.PHONY: all source mig kernel initrd smoke release bundle link-check

all: kernel initrd
	$(MAKE) bundle

## source: check out xnu-unkernel at $(XNU_UNKERNEL_COMMIT) into $(SOURCE),
## fetch the sources it pins and apply its patches (scripts/fetch.sh), take
## out the parts of XNU this build replaces (scripts/prepare-xnu.sh), then
## apply those of patches/. The checkout is made in $(SOURCE).tmp and renamed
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
		git init -q $(SOURCE).tmp/corecrypto; \
		git -C $(SOURCE).tmp/corecrypto remote add origin $(CORECRYPTO_REPO); \
		git -C $(SOURCE).tmp/corecrypto fetch -q --depth 1 origin $(CORECRYPTO_COMMIT); \
		git -C $(SOURCE).tmp/corecrypto -c advice.detachedHead=false checkout -q --detach FETCH_HEAD; \
		as='-c user.name=xnu-wasm -c user.email=xnu-wasm@localhost -c commit.gpgsign=false'; \
		for pair in $(PATCHED); do \
			if [ $$pair = xnu:xnu-src ]; then \
				sh scripts/prepare-xnu.sh $(SOURCE).tmp/xnu-src $(SOURCE).tmp/corecrypto; \
				git -C $(SOURCE).tmp/xnu-src $$as commit -q -m 'Take out corecrypto and the header of kwemu'; \
			fi; \
			git -C $(SOURCE).tmp/$${pair#*:} $$as am -q $(CURDIR)/patches/$${pair%%:*}/*.patch; \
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

## kernel: build the kernel. An empty KWEMU leaves out the emulator
## xnu-unkernel links into it: the host gives the kernel the processor its
## programs run on. LLVM names the directory of clang and wasm-ld; wasm-opt
## is taken from PATH. CCC_OVERRIDE_OPTIONS adds an option to each run of
## clang: the names of source files in the kernel's messages leave out the
## directory of the checkout, so that the kernel does not depend on it. -MD
## has clang write what each object was compiled from, for scripts/notices.py,
## which writes $(NOTICES).
## The section source is the notice the Apple Public Source License (2.3) wants
## in the executable itself.
kernel: mig
	cd $(SOURCE) && KWEMU= CCC_OVERRIDE_OPTIONS='# +-ffile-prefix-map=$(abspath $(SOURCE))/= +-MD' python3 scripts/kbuild.py
	$(if $(LLVM),$(LLVM)/)llvm-objcopy --add-section=source=release/SOURCE $(KERNEL)
	python3 scripts/notices.py $(SOURCE) > $(NOTICES)

## initrd: build the root file system. zig is taken from PATH. The site the
## script takes ncurses from does not give the archive to every machine, so
## the same archive is put where the script looks first, from GNU. The script
## compares its digest, and asks that site if this has failed.
## zsh's configure would look at the machine that builds it for the directory
## of a process's open files and for the default PATH: the zsh_cv_ variables
## give it macOS's. BusyBox keeps the pointer to a command's variables in a
## constant it assigns to, which clang reads before the assignment;
## BB_GLOBAL_CONST is its own way out (include/libbb.h), and every make the
## script runs takes CONFIG_EXTRA_CFLAGS from MAKEFLAGS.
initrd: source
	mkdir -p $(SOURCE)/build/ports/src
	-test -e $(SOURCE)/build/ports/src/$(NCURSES) || \
		curl -fsSL --retry 2 -o $(SOURCE)/build/ports/src/$(NCURSES) https://ftp.gnu.org/gnu/ncurses/$(NCURSES)
	cd $(SOURCE) && \
		zsh_cv_sys_path_dev_fd=/dev/fd zsh_cv_cs_path=/usr/bin:/bin:/usr/sbin:/sbin \
		MAKEFLAGS=CONFIG_EXTRA_CFLAGS=-DBB_GLOBAL_CONST= \
		python3 scripts/build-userland.py

## smoke: boot the kernel in Node, with the root file system, up to its
## first program.
smoke:
	python3 scripts/smoke.py $(SOURCE)

## bundle: translate the kernel made by make kernel into $(BUNDLE), a Go
## module: the translation, the root file system made by make initrd, the
## digest of the module translated, module/, and the licenses and notices of
## what the bundle carries, of which THIRD-PARTY.md tells. Those of the root
## file system's programs are copied from the sources they were built from.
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
	cp module/go.mod module/bundle.go module/APPLE_LICENSE $(NOTICES) release/SOURCE THIRD-PARTY.md $(BUNDLE)/
	cp $(SOURCE)/xnu-src/osfmk/corecrypto/LICENSE $(BUNDLE)/MPL_LICENSE
	mkdir $(BUNDLE)/licenses
	cp $(PORTS)/busybox/LICENSE $(BUNDLE)/licenses/busybox.txt
	cp $(PORTS)/bash-src/COPYING $(BUNDLE)/licenses/bash.txt
	cp $(PORTS)/zsh-src/LICENCE $(BUNDLE)/licenses/zsh.txt
	cp $(PORTS)/ncurses-src/COPYING $(BUNDLE)/licenses/ncurses.txt
	cp $(PORTS)/neofetch/LICENSE.md $(BUNDLE)/licenses/neofetch.txt
	cp $(SOURCE)/tools/musl/COPYRIGHT $(BUNDLE)/licenses/musl.txt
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

## release: stage the release's assets in $(RELEASE), which must not exist yet:
## the kernel with its licenses and notices (xnu-wasm.tar.gz), the bundle
## (xnu_wasm2go.tar.gz), and the sha256 manifest of the bundle's files
## (xnu_wasm2go.sha256).
release:
	mkdir $(RELEASE) $(RELEASE)/xnu-wasm
	cp $(KERNEL) $(NOTICES) release/README.md release/SOURCE module/APPLE_LICENSE THIRD-PARTY.md $(RELEASE)/xnu-wasm/
	cp $(SOURCE)/xnu-src/osfmk/corecrypto/LICENSE $(RELEASE)/xnu-wasm/MPL_LICENSE
	tar -czf $(RELEASE)/xnu-wasm.tar.gz -C $(RELEASE) xnu-wasm
	tar -czf $(RELEASE)/xnu_wasm2go.tar.gz -C $(BUNDLE) .
	( cd $(BUNDLE) && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 shasum -a 256 ) > $(RELEASE)/xnu_wasm2go.sha256
	shasum -a 256 $(KERNEL) $(RELEASE)/xnu-wasm.tar.gz $(RELEASE)/xnu_wasm2go.tar.gz $(RELEASE)/xnu_wasm2go.sha256

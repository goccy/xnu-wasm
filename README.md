# xnu-wasm

Builds Apple's XNU kernel for WebAssembly from source and translates it into
Go with [wasm2go](https://github.com/goccy/wasm2go).

The wasm64 port of XNU is
[LakoMoor/xnu-unkernel](https://github.com/LakoMoor/xnu-unkernel)'s. This
repository pins one commit of it, adds the patches of `patches/`, which let
the kernel run ordinary macOS programs, and turns the kernel into a Go module.

## What the patches change

| Directory | Applies to | What |
| --- | --- | --- |
| `patches/xnu/` | XNU 12377.121.6 with xnu-unkernel's port | The processor programs run on, the wall clock, the commpage, the memory behind kernel addresses, files and FIFOs of the root file system, the console's input and output, connections to the host, and a file system for the host's files |
| `patches/libpthread/` | libpthread-539's kernel half | Threads of 64-bit programs |
| `patches/corecrypto/` | [Vali0004/corecrypto](https://github.com/Vali0004/corecrypto) | What XNU needs of it, on wasm64 |

Before that, `scripts/prepare-xnu.sh` puts that MPL-2.0 implementation of
corecrypto in the place of Apple's, which may not be redistributed.

## The processor

The kernel does not hold an emulator for its programs, which are arm64 ones.
It imports a processor from its host, the module `guest_cpu`:
`osfmk/wasm/guest_cpu.h` in the patched sources describes its functions.
[go-macos](https://github.com/goccy/go-macos) has one in Go.

## Connections to the host, and the host's files

Programs and the host connect to each other with sockets of `AF_VSOCK`: the
host has address 2, the guest 3. The kernel gives and takes the packets of
virtio-vsock through the module `host_vsock`, which
`bsd/dev/wasm/host_vsock.h` describes. A host without them gives anything but
0 for `start`.

The file system type `9p` has the files of a server that speaks 9P2000.L. A
program connects a stream socket to the server, such as one of the host's, and
gives it to `mount(2)` with the arguments of `bsd/miscfs/p9fs/p9fs.h`. The
server decides about names, owners and permissions. FIFOs, sockets, devices
and extended attributes are not supported.

## Building

Needed are git, Go, Python 3, Node 24, make, bison, flex, a C compiler, LLVM
23.1.5 (clang, lld and the binary utilities; `LLVM` names their directory), Zig
0.16.0 and Binaryen 133's `wasm-opt`. `.github/actions/toolchain` installs
them on Ubuntu 24.04. With these versions of LLVM and Binaryen the kernel is
the same, byte for byte, wherever it is built.

```sh
make kernel      # fetch and patch the sources, and build the kernel
make initrd      # build the root file system: shells and BusyBox
make smoke       # boot them in Node, up to the first program
make bundle      # translate the kernel into the Go module build/xnuwasm2go
make link-check  # link a program against the module for every target
make release     # stage the assets of a release in build/release
```

`make bundle` takes about 20 minutes and 12 GB of memory. Everything is
written to `build/`, and nothing in the Makefile deletes a directory: after a
change of the patches or of the pinned commit, remove `build/_xnu-unkernel`
yourself, and `build/release` or `build/xnuwasm2go` before making them again.

## Releases

A tag `v*` has CI (`.github/workflows/release.yml`) build these from source,
attest them and publish them:

| File | What |
| --- | --- |
| `xnu_wasm2go.tar.gz` | The module `github.com/goccy/xnuwasm2go`: the kernel's translation, the root file system (`initrd.cpio`), and their licenses and notices. [xnuwasm2go](https://github.com/goccy/xnuwasm2go) downloads and extracts it. |
| `xnu_wasm2go.sha256` | The sha256 manifest of the module's files. The release's attestation covers it, and through it each extracted file. |
| `xnu-wasm.tar.gz` | The kernel, `xnu.wasm`, with its licenses, the notices of all it was compiled from, and where its source code is. |

To verify the module's files, run in the directory they were extracted to:

```sh
gh attestation verify xnu_wasm2go.sha256 \
  --repo goccy/xnu-wasm \
  --signer-workflow goccy/xnu-wasm/.github/workflows/release.yml
shasum -a 256 -c xnu_wasm2go.sha256
```

## License

This repository's own code is under the MIT license (`LICENSE`). Each
patch is under the license of what it changes: APSL-2.0 in `patches/xnu` and
`patches/libpthread`, MPL-2.0 in `patches/corecrypto`.
`corecrypto/ccdrbg_nisthmac.c` is PureDarwin's, MPL-2.0 or BSD-2-Clause.

What the build makes is not covered by that. [THIRD-PARTY.md](THIRD-PARTY.md)
lists what it is made of, with the licenses and where the sources are; read the
terms of those parts before you distribute what you built.

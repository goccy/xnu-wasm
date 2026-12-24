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
| `patches/xnu/` | XNU 12377.121.6 with xnu-unkernel's port | Threads' TSD base, the wall clock, the commpage, the memory behind kernel addresses, and files and FIFOs of the root file system |
| `patches/libpthread/` | libpthread-539's kernel half | Threads of 64-bit programs |
| `patches/kwemu/` | kwemu, the AArch64 processor of [pithings/unkernel](https://github.com/pithings/unkernel) the guest's programs run on | `TPIDRRO_EL0`, and the LDAPR, LDAPUR and STLUR instructions |

## Building

Needed are git, Go, Python 3, Node 24, make, bison, flex, a C compiler, LLVM
23 (clang, lld and the binary utilities; `LLVM` names their directory), Zig
0.16.0 and Binaryen 133's `wasm-opt`. `.github/actions/toolchain` installs
them on Ubuntu 24.04.

```sh
make kernel      # fetch and patch the sources, and build the kernel
make initrd      # build the root file system: shells and BusyBox
make smoke       # boot them in Node and run some programs
make bundle      # translate the kernel into the Go module build/xnuwasm2go
make link-check  # link a program against the module for every target
```

`make bundle` takes about 20 minutes and 12 GB of memory. Everything is
written to `build/`, and nothing in the Makefile deletes a directory: after a
change of the patches or of the pinned commit, remove `build/_xnu-unkernel`
yourself, and `build/xnuwasm2go` before translating again.

## License

This repository's own code is under the MIT license (`LICENSE`). Each
patch is under the license of what it changes: APSL-2.0 in `patches/xnu` and
`patches/libpthread`, GPL-2.0-or-later in `patches/kwemu`.

What the build makes is not covered by that, and this repository does not
distribute it. [THIRD-PARTY.md](THIRD-PARTY.md) lists what it is made of; read
the terms of those parts before you distribute a kernel you built.

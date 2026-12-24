# Third-party software

What a kernel and a Go module built with
[xnu-wasm](https://github.com/goccy/xnu-wasm) carry that is not xnu-wasm's
own. xnu-wasm pins one commit of
[LakoMoor/xnu-unkernel](https://github.com/LakoMoor/xnu-unkernel) (its
Makefile, `XNU_UNKERNEL_COMMIT`), whose scripts pin the rest.

## The kernel

One WebAssembly module, and its translation into Go, holds all of these:

- **XNU** and the kernel half of **libpthread**, Apple's, APSL-2.0
  (`APPLE_LICENSE`), with the port of xnu-unkernel and xnu-wasm's patches.
- **corecrypto**, in XNU's source (`osfmk/corecrypto`,
  `EXTERNAL_HEADERS/corecrypto`). Besides the notice of the APSL-2.0, its files
  state that corecrypto is licensed under Apple's Internal Use License
  Agreement, which does not allow redistribution.
- **kwemu**, the guest's processor, from
  [pithings/unkernel](https://github.com/pithings/unkernel):
  GPL-2.0-or-later (`COPYING`), with xnu-wasm's patches. It includes parts of
  Zig's standard library, MIT.
- **wasm2go**'s runtime, MIT, in the translation only.

## The root file system (`initrd.cpio`)

- **BusyBox** 1.36.1, GPL-2.0-only
- **Bash** 5.2.37, GPL-3.0-or-later
- **zsh** 5.9, under its own permissive license
- **ncurses** 6.5, MIT-style license
- **neofetch** 7.1.0, MIT
- **musl** 1.2.5, MIT, which the programs are linked with, with xnu-unkernel's
  port to Darwin's system calls
- xnu-unkernel's own programs, BSD-2-Clause

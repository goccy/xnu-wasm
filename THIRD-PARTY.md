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
- **[Vali0004/corecrypto](https://github.com/Vali0004/corecrypto)**, a fork of
  [NeoDarwinOS/corecrypto](https://github.com/NeoDarwinOS/corecrypto), MPL-2.0
  (`MPL_LICENSE`), at the commit the Makefile pins (`CORECRYPTO_COMMIT`), with
  xnu-wasm's patch. Its SHA-1 and MD5 are adapted from LibTomCrypt, which is
  free for all purposes.
- `ccdrbg_nisthmac.c` of **[PureDarwin](https://github.com/PureDarwin)**,
  MPL-2.0 or BSD-2-Clause.
- **wasm2go**'s runtime, MIT, in the translation only.

It does not hold two parts of the sources the build fetches, which
`scripts/prepare-xnu.sh` takes out before the kernel is built: Apple's
corecrypto, whose files say that it may not be redistributed, and kwemu, the
emulator of [pithings/unkernel](https://github.com/pithings/unkernel),
GPL-2.0-or-later. The kernel asks its host for the processor its programs run
on.

## The root file system (`initrd.cpio`)

- **BusyBox** 1.36.1, GPL-2.0-only (`COPYING`)
- **Bash** 5.2.37, GPL-3.0-or-later
- **zsh** 5.9, under its own permissive license
- **ncurses** 6.5, MIT-style license
- **neofetch** 7.1.0, MIT
- **musl** 1.2.5, MIT, which the programs are linked with, with xnu-unkernel's
  port to Darwin's system calls
- xnu-unkernel's own programs, BSD-2-Clause

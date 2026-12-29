# Third-party software

What [xnu-wasm](https://github.com/goccy/xnu-wasm)'s outputs carry that is not
xnu-wasm's own, under which license, and where its source is. The outputs are
the kernel (`xnu.wasm`) and the Go module
[github.com/goccy/xnuwasm2go](https://github.com/goccy/xnuwasm2go), which holds
the kernel's translation into Go and a root file system. Each has a copy of this
file. xnu-wasm's own code is MIT
([its LICENSE](https://github.com/goccy/xnu-wasm/blob/main/LICENSE)).

Every input is pinned: xnu-wasm's Makefile names one commit of
[LakoMoor/xnu-unkernel](https://github.com/LakoMoor/xnu-unkernel)
(`XNU_UNKERNEL_COMMIT`), whose `scripts/fetch.sh` and
`scripts/build-userland.py` name the versions and digests of the rest.
xnu-wasm at the tag of a release builds all of that release from them
(`make kernel initrd bundle`).

## The kernel (`xnu.wasm`; the Go code and `data.bin` of the module)

One WebAssembly module, and its translation into Go, holds all of these:

- **XNU** ([xnu-12377.121.6](https://github.com/apple-oss-distributions/xnu/tree/xnu-12377.121.6))
  and the kernel half of **libpthread**
  ([libpthread-539](https://github.com/apple-oss-distributions/libpthread/tree/libpthread-539)),
  Apple's, APSL-2.0 (`APPLE_LICENSE`), with the port of xnu-unkernel (its
  `patches/xnu` and `patches/libpthread`) and xnu-wasm's patches (`patches/xnu`
  and `patches/libpthread`), under the same license. `NOTICES` has the notices
  of every file the kernel was compiled from.
- **[Vali0004/corecrypto](https://github.com/Vali0004/corecrypto)**, a fork of
  [NeoDarwinOS/corecrypto](https://github.com/NeoDarwinOS/corecrypto), MPL-2.0
  (`MPL_LICENSE`), at the commit xnu-wasm's Makefile pins (`CORECRYPTO_COMMIT`),
  with xnu-wasm's patch (`patches/corecrypto`). Its SHA-1 and MD5 are adapted
  from LibTomCrypt, which is free for all purposes.
- `ccdrbg_nisthmac.c` of **[PureDarwin](https://github.com/PureDarwin)**,
  MPL-2.0 or BSD-2-Clause, of which xnu-wasm's `corecrypto/` has a copy.
- **[wasm2go](https://github.com/goccy/wasm2go)**'s runtime, MIT, in the
  translation only: Copyright (c) 2026 Masaaki Goshima. It is in `base/`, with
  the declarations the translation generates for this module.

It does not hold two parts of the sources the build fetches, which
`scripts/prepare-xnu.sh` takes out before the kernel is built: Apple's
corecrypto, whose files say that it may not be redistributed, and kwemu, the
emulator of [pithings/unkernel](https://github.com/pithings/unkernel),
GPL-2.0-or-later. The kernel asks its host for the processor its programs run
on.

## The root file system (`initrd.cpio` of the module)

An archive of programs that run on the kernel and are no part of it.
xnu-unkernel's `scripts/build-userland.py`, at the pinned commit, builds them
from the archives below, whose digests it names, with the changes in its
`patches/`, the configuration `patches/busybox/config`, and the settings
xnu-wasm's `make initrd` adds. The license texts are the archives' own, copied
to the module's `licenses/`.

- **BusyBox** 1.36.1, GPL-2.0-only (`busybox.txt`):
  <https://busybox.net/downloads/busybox-1.36.1.tar.bz2>, with
  `patches/busybox/xnu.patch`.
- **Bash** 5.2.37, GPL-3.0-or-later (`bash.txt`):
  <https://ftp.gnu.org/gnu/bash/bash-5.2.37.tar.gz>.
- **zsh** 5.9, under its own permissive license (`zsh.txt`):
  <https://www.zsh.org/pub/old/zsh-5.9.tar.xz>.
- **ncurses** 6.5, under an MIT-style license (`ncurses.txt`), which the shells
  are linked with: <https://ftp.gnu.org/gnu/ncurses/ncurses-6.5.tar.gz>.
- **neofetch** 7.1.0, MIT (`neofetch.txt`):
  <https://github.com/dylanaraps/neofetch/tree/7.1.0>, with
  `patches/neofetch/xnu.patch`.
- **musl** 1.2.5, MIT, but for the parts its notice lists under permissive
  licenses of their own (`musl.txt`), which the programs are linked with:
  <https://musl.libc.org/releases/musl-1.2.5.tar.gz>, with xnu-unkernel's port
  to Darwin's system calls (`patches/musl`).
- **[Zig](https://ziglang.org)** 0.16.0's compiler_rt, MIT, which the programs
  are linked with: Copyright (c) Zig contributors.
- `launchd` and `sysctl`, xnu-unkernel's own programs, BSD-2-Clause: its
  `userland/init` and `userland/tools`.

## License texts

wasm2go's runtime and Zig's compiler_rt are under this notice, each with its
copyright line above:

```
Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

xnu-unkernel's programs are under this one. Their files state the license and no
copyright line:

```
Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

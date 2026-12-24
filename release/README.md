# XNU for WebAssembly

`xnu.wasm` is Apple's XNU kernel, changed and built for WebAssembly (wasm64)
by [xnu-wasm](https://github.com/goccy/xnu-wasm). It is no Apple product, and
Apple does not endorse it.

It needs a host that gives it its imports, among them a processor for the
arm64 programs it runs: [go-macos](https://github.com/goccy/go-macos) is one.
No program and no root file system is with it.

## Source code

`SOURCE` says where the source code is, and the kernel holds the same words in
its custom section `source`.

## Licenses

- `APPLE_LICENSE`: the Apple Public Source License 2.0, of XNU, libpthread's
  kernel half, and the changes to them
- `MPL_LICENSE`: the Mozilla Public License 2.0, of corecrypto
- `NOTICES`: the notices of every file the kernel was compiled from
- `THIRD-PARTY.md`: what the parts are and where they come from

The kernel comes without any warranty, as these licenses say.

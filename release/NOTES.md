Apple's XNU kernel, changed and built for WebAssembly (wasm64), and its
translation into Go. They are no Apple products, and Apple does not endorse
them.

- `xnu_wasm2go.tar.gz`: the Go module
  [github.com/goccy/xnuwasm2go](https://github.com/goccy/xnuwasm2go), the
  kernel's translation with a root file system. Its files are what
  `xnu_wasm2go.sha256` lists.
- `xnu-wasm.tar.gz`: the kernel, `xnu.wasm`.

CI built all three files from the sources this tag pins, and attested them (`gh
attestation verify FILE --repo goccy/xnu-wasm`). Each archive has the licenses
and notices of what it carries, and its `THIRD-PARTY.md` says where the source
code is.

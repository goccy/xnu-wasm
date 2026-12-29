// Package xnuwasm2go is Apple's XNU kernel, changed and built for WebAssembly
// by github.com/goccy/xnu-wasm and translated into Go. It is no Apple product,
// and Apple does not endorse it. It is under the Apple Public Source License
// 2.0 (APPLE_LICENSE), but for the parts THIRD-PARTY.md names, and SOURCE says
// where its source code is.
package xnuwasm2go

import _ "embed"

// Initrd is the root file system the kernel bundle carries (an
// uncompressed cpio archive): shells and BusyBox, linked statically. They are
// separate programs under licenses of their own, among them the GPL:
// THIRD-PARTY.md names each, and where its source code is.
//
//go:embed initrd.cpio
var Initrd []byte

// KernelDigest is the SHA-256, in hexadecimal, of the kernel
// WebAssembly module this package was generated from.
//
//go:embed kernel.sha256
var KernelDigest string

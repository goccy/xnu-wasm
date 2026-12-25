package xnuwasm2go

import _ "embed"

// Initrd is the root file system the kernel bundle carries (an
// uncompressed cpio archive): shells and BusyBox, linked statically.
//
//go:embed initrd.cpio
var Initrd []byte

// KernelDigest is the SHA-256, in hexadecimal, of the kernel
// WebAssembly module this package was generated from.
//
//go:embed kernel.sha256
var KernelDigest string

#!/usr/bin/env python3
"""Boots the kernel in Node up to the first instruction of its first program.

usage: smoke.py XNU_UNKERNEL

XNU_UNKERNEL is the checkout the kernel was built in, whose host/node.mjs is
the host. It has no processor for programs (the imports of guest_cpu.h): each
of these imports gives 52 there, which is no event a processor stops with, and
the kernel panics about it once it has started the first program.
"""
import subprocess
import sys

STARTED = b"load_init_program: attempting to load /sbin/launchd"
NO_PROCESSOR = b"unknown guest event 52"


def main():
    boot = subprocess.run(
        ["node", "host/node.mjs", "--seed", "1"], cwd=sys.argv[1], stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=180)
    at = boot.stdout.find(STARTED)
    if at < 0 or NO_PROCESSOR not in boot.stdout[at:]:
        sys.stdout.buffer.write(boot.stdout)
        sys.exit("smoke.py: the kernel did not reach its first program")
    print("XNU booted and entered its first program")


if __name__ == "__main__":
    main()

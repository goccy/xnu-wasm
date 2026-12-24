#!/usr/bin/env python3
"""Prints the notices of the sources a kernel was compiled from.

usage: notices.py XNU_UNKERNEL > NOTICES

XNU_UNKERNEL is the checkout the kernel was built in. The dependency files
clang wrote beside the objects (its option -MD, which the Makefile adds) name
every source and header. A notice is a comment that speaks of a copyright or a
license; it is printed once, under the names of the files that have it.
"""
import os
import re
import sys

# What makes a comment a notice.
NOTICE = re.compile(r"copyright|licen[cs]e|permission|redistribut|all rights reserved|public domain", re.I)


def dependencies(path):
    """The files a dependency file names, a rule of make: OBJECT: FILE..."""
    with open(path, encoding="utf-8") as f:
        text = f.read().replace("\\\n", " ")
    names = re.findall(r"(?:\\.|[^\s\\])+", text)
    return [re.sub(r"\\(.)", r"\1", n).replace("$$", "$") for n in names if not n.endswith(":")]


def comments(text):
    """The comments of C source, a run of // lines as one."""
    found, line, i, n = [], [], 0, len(text)
    while i < n:
        c = text[i]
        if text.startswith("/*", i):
            end = text.find("*/", i + 2)
            end = n if end < 0 else end
            found.append(text[i + 2:end])
            i = end + 2
        elif text.startswith("//", i):
            end = text.find("\n", i)
            end = n if end < 0 else end
            line.append(text[i + 2:end])
            i = end + 1
            continue  # the next line may go on with it
        elif c in "\"'":
            i += 1
            while i < n and text[i] not in (c, "\n"):
                i += 2 if text[i] == "\\" else 1
            i += 1
        else:
            i += 1
            if c in " \t":
                continue
        if line:
            found.append("\n".join(line))
            line = []
    if line:
        found.append("\n".join(line))
    return found


def tidy(comment):
    """A comment without the asterisks and blank lines around it."""
    lines = [re.sub(r"^\s*\*+ ?|^\s?", "", s).rstrip(" \t*") for s in comment.splitlines()]
    while lines and not lines[0]:
        lines.pop(0)
    while lines and not lines[-1]:
        lines.pop()
    return "\n".join(lines)


def main():
    root = os.path.realpath(sys.argv[1])
    out = os.path.join(root, "build", "kernel")
    files = set()
    for d, _, names in os.walk(os.path.join(out, "obj")):
        for name in names:
            if name.endswith(".o"):
                rule = os.path.join(d, name[:-2] + ".d")
                for f in dependencies(rule):
                    # The one name that is relative is that of a header of
                    # macros scripts/kbuild.py writes for each component.
                    if f == "meta_features.h":
                        continue
                    if not os.path.isabs(f):
                        sys.exit("notices.py: %s names %s, which is relative" % (rule, f))
                    files.add(os.path.realpath(f))
    if not files:
        sys.exit("notices.py: no dependency files in %s" % out)

    notices = {}  # the words of a notice: its text and the files that have it
    for f in sorted(files):
        with open(f, encoding="utf-8", errors="replace") as h:
            text = h.read()
        # Outside the checkout are only the compiler's own headers.
        name = os.path.relpath(f, root) if f.startswith(root + os.sep) else "clang: " + os.path.basename(f)
        for c in comments(text):
            if NOTICE.search(c):
                t = tidy(c)
                _, where = notices.setdefault(" ".join(t.split()), (t, []))
                if name not in where:
                    where.append(name)

    print("The notices of the %d sources and headers this kernel was compiled from." % len(files))
    for text, where in notices.values():
        print("\n" + "=" * 78 + "\n" + "\n".join(where) + "\n" + "-" * 78 + "\n" + text)


if __name__ == "__main__":
    main()

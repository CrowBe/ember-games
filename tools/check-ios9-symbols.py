#!/usr/bin/env python3
"""Fail if the app binary imports a symbol that iOS 9 does not export.

We build against the iOS 10.3 SDK (the theos 9.3 SDK cannot link), so an iOS 10-only
API call (e.g. UIGraphicsImageRenderer) would pull in symbols that make dyld abort at launch
on the iPad mini. Check every undefined symbol against the iOS 9.3 SDK stubs.

Usage: check-ios9-symbols.py <binary>
"""
import os
import re
import subprocess
import sys

THEOS = os.environ.get("THEOS", os.path.expanduser("~/theos"))
SDK9 = os.path.join(THEOS, "sdks", "iPhoneOS9.3.sdk")
NM = os.path.join(THEOS, "toolchain", "linux", "iphone", "bin", "llvm-nm")
# Exported on iOS 9 but missing from the theos SDK stubs (see tools/patch-sdk.sh).
KNOWN_GOOD = {"_bcmp", "_bzero", "_memccpy", "_memchr", "_memcmp", "_memcpy", "_memmove",
              "_memset", "_memset_pattern16", "_memset_pattern4", "_memset_pattern8",
              "_strchr", "_strcmp", "_strncmp", "dyld_stub_binder"}


def sdk_exports():
    syms = set()
    token = re.compile(r"[A-Za-z_$][\w$.]*")
    for root, _, files in os.walk(SDK9):
        for f in files:
            if not f.endswith(".tbd"):
                continue
            text = open(os.path.join(root, f), errors="replace").read()
            # objc-classes/ivars in v1 stubs are listed without their prefixes.
            section = None
            for line in text.splitlines():
                m = re.match(r"\s*(?:- )?\s*([a-z-]+):", line)
                if m:
                    section = m.group(1)
                    line = line[m.end():]
                for t in token.findall(line):
                    if section == "objc-classes":
                        name = t.lstrip("_")
                        syms.update({"_OBJC_CLASS_$_" + name, "_OBJC_METACLASS_$_" + name})
                    elif section == "objc-ivars":
                        syms.add("_OBJC_IVAR_$_" + t.lstrip("_"))
                    else:
                        syms.add(t)
    return syms


def main():
    if not os.path.isdir(SDK9):
        print(f"warning: {SDK9} missing; skipping iOS 9 symbol check")
        return 0
    out = subprocess.run([NM, "-u", sys.argv[1]], capture_output=True, text=True, check=True).stdout
    imported = {l.strip() for l in out.splitlines() if l.strip()}
    missing = sorted(s for s in imported - sdk_exports() if s not in KNOWN_GOOD)
    if missing:
        print("error: binary imports symbols that iOS 9 does not export:")
        for s in missing:
            print("   ", s)
        return 1
    print(f"iOS 9 symbol check: all {len(imported)} imported symbols exist on iOS 9.3")
    return 0


if __name__ == "__main__":
    sys.exit(main())

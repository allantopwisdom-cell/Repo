#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p out
xcrun --sdk macosx clang -fobjc-arc -Wall -Wextra -O2 Tests.m -framework Foundation -framework CoreFoundation -o out/check
./out/check
xcrun --sdk iphoneos clang -isysroot "$(xcrun --sdk iphoneos --show-sdk-path)" \
  -target arm64e-apple-ios16.0 -fobjc-arc -Wall -Os -bundle -Wl,-dead_strip \
  Status.m Snapshot.m libPreferences.tbd -framework UIKit -framework Foundation -framework CoreFoundation -o out/STROStatus
codesign -f -s - --timestamp=none -i org.allantopwisdom.swaptunestatus out/STROStatus
codesign --verify -v out/STROStatus
xcrun otool -L out/STROStatus
xcrun nm -u out/STROStatus > out/imports
if grep -E ' _(system|popen|execve|spawn|posix_spawn|write|fwrite|unlink|rename|chmod|task_for_pid|memorystatus_control|dlopen|dlsym)$' out/imports; then exit 1; fi
python3 package.py

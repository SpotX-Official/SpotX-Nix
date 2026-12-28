#!/usr/bin/env bash

set -euo pipefail

appPath="${1:-result/Applications/Spotify.app}"
appBinary="${appPath}/Contents/MacOS/Spotify"
[[ -d "${appPath}" ]] || {
  echo "Spotify.app not found: ${appPath}" >&2
  exit 1
}
[[ -f "${appBinary}" ]] || {
  echo "Spotify executable not found: ${appBinary}" >&2
  exit 1
}
archs=$(lipo -archs "${appBinary}")
[[ " ${archs} " == *" arm64 "* ]] || {
  echo "Expected an arm64 Spotify executable, found: ${archs}" >&2
  exit 1
}
leftover=$(find "${appPath}" -type f \( -name '*.bak' -o -name '.spotx*' \) -print -quit)
[[ -z "${leftover}" ]] || {
  echo "Unexpected SpotX build artifact: ${leftover}" >&2
  exit 1
}
find "${appPath}" -type f -print0 | while IFS= read -r -d '' file; do
  fileType=$(file -b "${file}")
  [[ "${fileType}" == *Mach-O* ]] || continue
  # Use a descriptor so otool treats parentheses in helper names literally.
  # Match only indented dependency rows, excluding otool's file headers.
  reference=$(otool -arch all -L /dev/fd/3 3<"${file}" | awk '/^[[:blank:]]+\/nix\/store\//')
  [[ -z "${reference}" ]] || {
    echo "Unexpected Nix store reference in ${file}:" >&2
    echo "${reference}" >&2
    exit 1
  }
done
/usr/bin/codesign --verify --deep --strict --verbose=2 "${appPath}"
echo "Verified arm64 Spotify application and complete bundle signature"

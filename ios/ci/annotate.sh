#!/usr/bin/env bash
# Turn xcodebuild errors into GitHub annotations (readable from the checks API).
log="$1"
root="${GITHUB_WORKSPACE:-$PWD}/"
# Compiler errors with file/line, de-duplicated.
grep -E "^/.+:[0-9]+:[0-9]+: error: " "$log" | sort -u | head -40 | while IFS= read -r line; do
  file="${line%%:*}"; rest="${line#*:}"
  ln="${rest%%:*}"; rest="${rest#*:}"
  col="${rest%%:*}"; msg="${rest#*: error: }"
  echo "::error file=${file#$root},line=$ln,col=$col::$msg"
done
# Other errors (signing, export, upload).
grep -E "(^| )error: |^Error |failed|FAILED" "$log" | grep -vE "^/.+:[0-9]+:[0-9]+: error: " | sort -u | head -15 | while IFS= read -r line; do
  echo "::error::${line:0:900}"
done
tail -40 "$log"

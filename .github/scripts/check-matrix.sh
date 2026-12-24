#!/usr/bin/env bash
# Check that .github/matrix.json, the Dockerfiles and the README agree.
# shellcheck disable=SC2016 # backticks in the patterns are literal Markdown
set -euo pipefail
cd "$(dirname "$0")/../.."

MATRIX=.github/matrix.json
STATUS=0

# Errors inside the $(...) arguments below would be lost, so fail early here.
jq empty "$MATRIX"

compare() {
  if ! diff -u --label "$1" --label "$2" <(printf '%s\n' "$3") <(printf '%s\n' "$4"); then
    echo "::error::$1 and $2 do not match"
    STATUS=1
  fi
}

compare "Dockerfiles on disk" "dockerfile entries in $MATRIX" \
  "$(find . -name '*.Dockerfile' | sed 's|^\./||' | sort)" \
  "$(jq -r '.[].dockerfile' "$MATRIX" | sort)"

# A tag is always <family>-<version>, derived from <family>/<version>.Dockerfile.
compare "tags derived from Dockerfile paths" "tag entries in $MATRIX" \
  "$(jq -r '.[].dockerfile | sub("\\.Dockerfile$"; "") | sub("/"; "-")' "$MATRIX" | sort)" \
  "$(jq -r '.[].tag' "$MATRIX" | sort)"

# Second column of the "Supported tags" table.
compare "README supported tags table" "tag entries in $MATRIX" \
  "$(sed -n '/^## Supported tags/,/^## End-of-life/p' README.md \
    | awk -F'|' '/^\| [A-Za-z]/ && $2 !~ /Family/ { print $3 }' \
    | grep -oE '`[^`]+`' | tr -d '`' | sort)" \
  "$(jq -r '.[].tag' "$MATRIX" | sort)"

compare "README end-of-life list" "eol entries in $MATRIX" \
  "$(sed -n '/^## End-of-life images/,/^## Pinning/p' README.md \
    | sed -nE 's/^- `([^`]+)`$/\1/p' | sort)" \
  "$(jq -r '.[] | select(.eol == true) | .tag' "$MATRIX" | sort)"

[ "$STATUS" -eq 0 ] && echo "Matrix, Dockerfiles and README agree"
exit "$STATUS"

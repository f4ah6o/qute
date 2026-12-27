#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"${CC:-gcc}" -std=c11 -O2 -Wall -Wextra -Werror \
  -fsanitize=undefined -fno-sanitize-recover=all check.c -o "$work/check"
node compare.cjs "$work/check"

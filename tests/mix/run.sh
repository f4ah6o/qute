#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d "${TMPDIR:-/tmp}/qute-mix.XXXXXX")
trap 'rm -rf "$work"' EXIT INT TERM
"${CC:-gcc}" -std=c11 -O2 -Wall -Wextra -Werror \
  -fsanitize=undefined -fno-sanitize-recover=all check.c -o "$work/check"
"${NODE:-node}" compare.cjs "$work/check"

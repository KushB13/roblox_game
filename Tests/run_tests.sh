#!/usr/bin/env bash
# Tests the gameplay rules without Unreal. Needs any C++17 compiler.
set -euo pipefail
cd "$(dirname "$0")"
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
"${CXX:-c++}" -std=c++17 -Wall -Wextra -O1 -fsanitize=address,undefined core_tests.cpp -o "$out/core_tests"
"$out/core_tests"

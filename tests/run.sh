#!/bin/sh
# Runs every headless test. Needs `lune` on PATH (or LUNE=/path/to/lune).
cd "$(dirname "$0")/.." || exit 1
LUNE="${LUNE:-lune}"
out=$(mktemp -d)
pids=""
"$LUNE" run tests/rules >"$out/rules" 2>&1 & pids="$pids $!"
for s in server desktop touch; do
	"$LUNE" run tests/boot -- $s >"$out/boot_$s" 2>&1 & pids="$pids $!"
done
for s in weapons parts upgrades compounds1 compounds2 compounds3 compounds4; do
	"$LUNE" run tests/balance -- $s >"$out/z_$s" 2>&1 & pids="$pids $!"
done
code=0
for p in $pids; do wait "$p" || code=1; done
cat "$out"/*
rm -r "$out"
exit $code

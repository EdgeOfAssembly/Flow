#!/bin/bash
# Spec conformance runner: each cNN_*.flow is compiled through
#   (1) flowc --emit-c + gcc -std=c23 -Wall -Wextra   and   (2) flowc -o (libtcc native),
# and both stdouts (+ exit code) must equal cNN_*.expected.
# nNN_*.fail.flow must be rejected by flowc (non-zero exit, no binary).
# gNN_* are audit-gap tests (flow-core-audit G1..G19), same rules as cNN_/nNN_.
# Per-test extras:  NAME.flags   extra flowc flags for both paths (e.g. --release)
#                   NAME.absent  one string per line that must NOT appear in the
#                                emitted C or in either binary (dead-code checks)
#                   NAME.nowarn  gcc (-Wall -Wextra) and tcc must compile it with no warnings (#95)
#                   NAME.err     ERE that flowc's stderr must match on a reject
#                   NAME.errcount  exact count of "semantic error:" lines on a reject
#                   NAME.trap    must-trap test: stderr is kept apart from stdout
#                                (NAME.expected = stdout + rc, e.g. rc=134), and
#                                every line of NAME.trap is an ERE some stderr
#                                line must match (D6: "flow: <what> at f:l:c")
set -u
HERE=$(cd "$(dirname "$0")" && pwd); FLOW=$(cd "$HERE/../.." && pwd)
FLOWC=${FLOWC:-$(command -v flowc || echo "$FLOW/flowc")}; CC=${CC:-gcc}
[ -x "$FLOWC" ] || { echo "flowc not found: put it on PATH or set FLOWC=/path/to/flowc" >&2; exit 2; }
export FLOWC_STDLIB=${FLOWC_STDLIB:-$FLOW/stdlib}
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
pass=0; fail=0; xfail=0; xpass=0
res() { # name tag ok ; xfail marker: NAME.xfail (all backends) or NAME.<tag>.xfail
  local xf="$HERE/$1.xfail"; [ -f "$xf" ] || xf="$HERE/$1.$2.xfail"
  if [ -f "$xf" ]; then
    if [ "$3" = 1 ]; then xpass=$((xpass+1)); echo "XPASS $1 [$2] (remove $(basename "$xf"))"; else xfail=$((xfail+1)); echo "XFAIL $1 [$2]: $(cat "$xf")"; fi
  elif [ "$3" = 1 ]; then pass=$((pass+1)); echo "PASS $1 [$2]"
  else fail=$((fail+1)); echo "FAIL $1 [$2]"; fi; }
for t in "$HERE"/c*.flow "$HERE"/g*.flow; do
  case "$t" in *.fail.flow) continue;; esac
  n=$(basename "$t" .flow); exp="$HERE/$n.expected"
  fl=(); [ -f "$HERE/$n.flags" ] && read -r -a fl < "$HERE/$n.flags"
  "$FLOWC" "${fl[@]}" --emit-c "$t" > "$W/$n.c" 2> "$W/$n.emit" &&
  $CC -std=c23 -Wall -Wextra -I"$FLOW" -I"$FLOW/third_party" -I"$(dirname "$(readlink -f "$FLOWC")")/third_party" -o "$W/$n.gcc" "$W/$n.c" -lm -lpthread 2> "$W/$n.cc" &&
  { (cd "$W" && timeout 10 "./$n.gcc" < /dev/null > "$W/$n.gout" 2> "$W/$n.gerr"; echo "rc=$?" >> "$W/$n.gout"); [ -f "$HERE/$n.trap" ] || cat "$W/$n.gerr" >> "$W/$n.gout"; } ||
  echo "BUILD-FAIL" > "$W/$n.gout"
  "$FLOWC" "${fl[@]}" -o "$W/$n.tcc" "$t" > "$W/$n.tccb" 2>&1 &&
  { (cd "$W" && timeout 10 "./$n.tcc" < /dev/null > "$W/$n.tout" 2> "$W/$n.terr"; echo "rc=$?" >> "$W/$n.tout"); [ -f "$HERE/$n.trap" ] || cat "$W/$n.terr" >> "$W/$n.tout"; } ||
  echo "BUILD-FAIL" > "$W/$n.tout"
  if [ -f "$HERE/$n.absent" ]; then
    while IFS= read -r a; do [ -n "$a" ] || continue
      for f in "$W/$n.c" "$W/$n.gcc" "$W/$n.tcc"; do
        if [ -f "$f" ] && grep -aqF -- "$a" "$f"; then
          echo "PRESENT: '$a' in $(basename "$f")" | tee -a "$W/$n.gout" >> "$W/$n.tout"; fi
      done; done < "$HERE/$n.absent"
  fi
  if [ -f "$HERE/$n.nowarn" ]; then
    grep -qi 'warning' "$W/$n.cc" 2>/dev/null && { echo "WARNING: gcc: $(grep -i warning "$W/$n.cc" | head -1)" >> "$W/$n.gout"; }
    grep -qi 'warning' "$W/$n.tccb" 2>/dev/null && { echo "WARNING: tcc: $(grep -i warning "$W/$n.tccb" | head -1)" >> "$W/$n.tout"; }
  fi
  if [ -f "$HERE/$n.trap" ]; then
    for p in g t; do
      while IFS= read -r re; do [ -n "$re" ] || continue
        grep -Eq -- "$re" "$W/$n.${p}err" 2>/dev/null || echo "TRAP-MISS: $re" >> "$W/$n.${p}out"
      done < "$HERE/$n.trap"; done
  fi
  for p in gcc tcc; do
    o="$W/$n.${p:0:1}out"
    if [ -f "$exp" ] && cmp -s "$o" "$exp"; then res "$n" "$p" 1
    else res "$n" "$p" 0; [ -f "$HERE/$n.xfail" ] || [ -f "$HERE/$n.$p.xfail" ] || diff "$exp" "$o" 2>/dev/null | sed 's/^/    /' | head -20
      [ -n "${KEEP:-}" ] && cp "$o" "$KEEP/$n.$p.out"; fi
  done
done
for t in "$HERE"/n*.fail.flow "$HERE"/g*.fail.flow; do
  [ -f "$t" ] || continue
  n=$(basename "$t" .flow)
  fl=(); [ -f "$HERE/$n.flags" ] && read -r -a fl < "$HERE/$n.flags"
  if "$FLOWC" "${fl[@]}" --emit-c "$t" > /dev/null 2> "$W/$n.err"; then res "$n" reject 0
  elif [ -f "$HERE/$n.err" ] && ! grep -Eq -f "$HERE/$n.err" "$W/$n.err"; then
    res "$n" reject 0; [ -f "$HERE/$n.xfail" ] || sed 's/^/    stderr: /' "$W/$n.err" | head -5
  elif [ -f "$HERE/$n.errcount" ]; then
    want=$(tr -d '[:space:]' < "$HERE/$n.errcount")
    got=$(grep -ce 'semantic error:' "$W/$n.err" || true)
    if [ "$got" != "$want" ]; then
      res "$n" reject 0
      [ -f "$HERE/$n.xfail" ] || { echo "    error count: $got, want $want"; sed 's/^/    stderr: /' "$W/$n.err" | head -8; }
    else res "$n" reject 1; fi
  else res "$n" reject 1; fi
done
echo "CONFORMANCE: $pass pass, $xfail xfail, $xpass xpass, $fail fail"
[ $fail = 0 ]

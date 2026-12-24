#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/setup-env.sh" "${1:-}"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail=0; ok() { echo "OK    $*"; }; bad() { echo "FAIL  $*"; fail=1; }

cat > "$T/a.c" <<'C'
#include <pthread.h>
#include <stdio.h>
#include <math.h>
static void *f(void *a){ return a; }
int main(void){ pthread_t t; pthread_create(&t,0,f,0); pthread_join(t,0); printf("%f\n", sin(1.0)); return 0; }
C
cat > "$T/b.cpp" <<'C'
#include <string>
#include <cstdio>
int main(){ std::string s="ok"; std::puts(s.c_str()); return 0; }
C

"$CC" $A30_CFLAGS -O2 -flto "$T/a.c" -o "$T/a.elf" -lpthread -lm 2>"$T/err" \
  && ok "C + pthread + libm (-flto)" || { bad "C compile"; cat "$T/err"; }
"$CXX" $A30_CFLAGS -O2 "$T/b.cpp" -o "$T/b.elf" 2>"$T/err" && ok "C++ (libstdc++)" || { bad "C++ compile"; cat "$T/err"; }

RE="${CROSS_COMPILE}readelf"
for f in "$T/a.elf" "$T/b.elf"; do
  [ -f "$f" ] || continue
  "$RE" -A "$f" | grep -q 'Tag_ABI_VFP_args: VFP registers' && ok "$(basename "$f"): hard-float" || bad "$(basename "$f"): not hard-float"
  "$RE" -A "$f" | grep -q 'Tag_CPU_arch: v7' && ok "$(basename "$f"): ARMv7" || bad "$(basename "$f"): not ARMv7"
  "$RE" -l "$f" | grep -q '/lib/ld-linux-armhf.so.3' && ok "$(basename "$f"): interpreter ld-linux-armhf" || bad "$(basename "$f"): wrong interpreter"
  echo "      highest GLIBC: $("$RE" -V "$f" | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -n1)"
done
exit "$fail"

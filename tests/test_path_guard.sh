#!/usr/bin/env bash
# shellcheck source=../lib/path_guard.sh
set -u

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
. "$root/lib/path_guard.sh"

pass=0
fail=0

check_eq() {
  local label="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'not ok: %s\n  expected: %s\n  actual:   %s\n' "$label" "$expected" "$actual"
  fi
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

path_guard_load_config ""

check_eq "first occurrence wins" "/a:/b:/c" "$(path_guard_clean "/a:/b:/a:/c")"

PG_MODE="last"
check_eq "last occurrence wins" "/b:/a:/c" "$(path_guard_clean "/a:/b:/a:/c")"
PG_MODE="first"

check_eq "empty entries dropped" "/a:/b" "$(path_guard_clean "/a::/b:")"

PG_DROP_RELATIVE=1
check_eq "relative entries dropped" "/a" "$(path_guard_clean "rel:/a:./b")"
PG_DROP_RELATIVE=0

PG_IGNORE=("/snap/bin" "/var/lib/flatpak/exports/bin")
check_eq "ignored entries removed" "/a:/b" "$(path_guard_clean "/a:/snap/bin:/b")"
PG_IGNORE=()

mkdir -p "$tmp/yes"
check_eq "missing dirs found" "$tmp/no" "$(path_guard_missing "$tmp/yes:$tmp/no")"

cat > "$tmp/path_guard.toml" <<'CFG'
mode = "last"
warn_missing = false
drop_empty = true
drop_relative = false
prefix = "test-guard"
show_removed = false
ignore = ["/snap/bin", "/opt/skip"]
CFG

path_guard_load_config "$tmp/path_guard.toml"
check_eq "config mode" "last" "$PG_MODE"
check_eq "config warn_missing" "0" "$PG_WARN_MISSING"
check_eq "config prefix" "test-guard" "$PG_PREFIX"
check_eq "config ignore count" "2" "${#PG_IGNORE[@]}"
check_eq "config ignore first" "/snap/bin" "${PG_IGNORE[0]}"

check_eq "apply keeps missing quiet" "$tmp/yes" "$(PATH="$tmp/yes:$tmp/no" path_guard_apply --config "$tmp/path_guard.toml" --quiet; printf '%s' "$PATH")"

printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]

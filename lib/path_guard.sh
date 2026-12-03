#!/usr/bin/env bash
# shellcheck shell=bash

path_guard_bool() {
  case "${1,,}" in
    true|1|yes|on) printf '1\n' ;;
    *) printf '0\n' ;;
  esac
}

path_guard_clean_value() {
  printf '%s' "$1" | tr -d '"'
}

path_guard_load_config() {
  local file="${1:-}" line key value inner item
  local -a raw=()
  PG_MODE="first"
  PG_WARN_MISSING=1
  PG_DROP_EMPTY=1
  PG_DROP_RELATIVE=0
  PG_PREFIX="path-guard"
  PG_SHOW_REMOVED=1
  PG_IGNORE=()
  if [ -n "$file" ] && [ -r "$file" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      line="${line%%#*}"
      line="${line#"${line%%[![:space:]]*}"}"
      line="${line%"${line##*[![:space:]]}"}"
      [ -z "$line" ] && continue
      case "$line" in
        *=*) ;;
        *) continue ;;
      esac
      key="${line%%=*}"
      value="${line#*=}"
      key="${key#"${key%%[![:space:]]*}"}"
      key="${key%"${key##*[![:space:]]}"}"
      value="${value#"${value%%[![:space:]]*}"}"
      value="${value%"${value##*[![:space:]]}"}"
      case "$key" in
        mode) PG_MODE="$(path_guard_clean_value "$value")" ;;
        warn_missing) PG_WARN_MISSING="$(path_guard_bool "$value")" ;;
        drop_empty) PG_DROP_EMPTY="$(path_guard_bool "$value")" ;;
        drop_relative) PG_DROP_RELATIVE="$(path_guard_bool "$value")" ;;
        prefix) PG_PREFIX="$(path_guard_clean_value "$value")" ;;
        show_removed) PG_SHOW_REMOVED="$(path_guard_bool "$value")" ;;
        ignore)
          PG_IGNORE=()
          if [ "${value:0:1}" = "[" ]; then
            inner="${value:1:${#value}-2}"
          else
            inner="$value"
          fi
          IFS=',' read -r -a raw <<< "$inner"
          for item in "${raw[@]}"; do
            item="${item#"${item%%[![:space:]]*}"}"
            item="${item%"${item##*[![:space:]]}"}"
            item="$(path_guard_clean_value "$item")"
            [ -n "$item" ] && PG_IGNORE+=("$item")
          done
          ;;
      esac
    done < "$file"
  fi
}

path_guard_is_ignored() {
  local entry="$1" item
  for item in "${PG_IGNORE[@]}"; do
    if [ "$entry" = "$item" ]; then
      return 0
    fi
  done
  return 1
}

path_guard_should_keep() {
  local entry="$1" seen="$2"
  if [ "$PG_DROP_EMPTY" = 1 ] && [ -z "$entry" ]; then
    return 1
  fi
  if path_guard_is_ignored "$entry"; then
    return 1
  fi
  if [ "$PG_DROP_RELATIVE" = 1 ] && [ "${entry#/}" = "$entry" ]; then
    return 1
  fi
  case ":$seen" in
    *":$entry:"*) return 1 ;;
  esac
  return 0
}

path_guard_clean() {
  local raw="${1:-}" mode="${PG_MODE:-first}" entry cleaned="" seen=":"
  local -a entries=()
  local i
  IFS=':' read -r -a entries <<< "$raw"
  if [ "$mode" = "last" ]; then
    for (( i=${#entries[@]}-1; i>=0; i-- )); do
      entry="${entries[i]}"
      path_guard_should_keep "$entry" "$seen" || continue
      seen="$seen$entry:"
      cleaned="$entry${cleaned:+:$cleaned}"
    done
  else
    for entry in "${entries[@]}"; do
      path_guard_should_keep "$entry" "$seen" || continue
      seen="$seen$entry:"
      cleaned="${cleaned:+$cleaned:}$entry"
    done
  fi
  printf '%s\n' "$cleaned"
}

path_guard_missing() {
  local raw="${1:-}" entry
  local -a entries=()
  IFS=':' read -r -a entries <<< "$raw"
  for entry in "${entries[@]}"; do
    [ -z "$entry" ] && continue
    [ -d "$entry" ] && continue
    printf '%s\n' "$entry"
  done
}

path_guard_count_entries() {
  local raw="${1:-}" count=0 entry
  local -a entries=()
  IFS=':' read -r -a entries <<< "$raw"
  for entry in "${entries[@]}"; do
    count=$((count + 1))
  done
  printf '%s\n' "$count"
}

path_guard_apply() {
  local config="" quiet=0 cleaned missing
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --config) config="${2:-}"; shift 2 ;;
      --quiet) quiet=1; shift ;;
      *) shift ;;
    esac
  done
  if [ -n "$config" ]; then
    path_guard_load_config "$config"
  fi
  cleaned="$(path_guard_clean "$PATH")"
  if [ "$PG_WARN_MISSING" = 1 ] && [ "$quiet" -eq 0 ]; then
    while IFS= read -r missing; do
      [ -n "$missing" ] || continue
      printf '%s: missing directory: %s\n' "$PG_PREFIX" "$missing" >&2
    done < <(path_guard_missing "$cleaned")
  fi
  PATH="$cleaned"
  export PATH
}

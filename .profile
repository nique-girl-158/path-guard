# shellcheck shell=bash
# Source this from ~/.profile after installing Path Guard.
path_guard_config="${PATH_GUARD_CONFIG:-$HOME/.config/path-guard/path_guard.toml}"
if [ -r "$HOME/.local/share/path-guard/lib/path_guard.sh" ]; then
  . "$HOME/.local/share/path-guard/lib/path_guard.sh"
  if [ -r "$path_guard_config" ]; then
    path_guard_apply --config "$path_guard_config"
  else
    path_guard_apply
  fi
fi
unset path_guard_config

#!/data/data/com.termux/files/usr/bin/sh
# uninstall.sh - remove exactly what install.sh created
#
# Non-interactive by design: this script never prompts, so it is safe to run
# from a script. FORCE=1 is accepted and changes nothing; it exists only so a
# caller can state that no prompt is wanted.
#
# Environment overrides (must match the installer):
#   CC_CACHE_DIR      clone and work directory     (default $HOME/.cache/claude-v)
#   CC_LIB_DIR        directory of patched binary  (default $HOME/.local/lib/claude-v)
#   CC_BIN_DIR        directory of the launcher    (default $PREFIX/bin)
#   REMOVE_USER_DATA=1  also remove $HOME/.claude
#
# Default behaviour removes only installer output: the patched binary, the
# pre-patch copy, the preloaded syscall shim, the launcher and the cache.
# The user data directory $HOME/.claude, including settings.json, is preserved.

set -eu

CACHE_DIR="${CC_CACHE_DIR:-$HOME/.cache/claude-v}"
LIB_DIR="${CC_LIB_DIR:-$HOME/.local/lib/claude-v}"
BIN_PATH="$LIB_DIR/claude"
SHIM="$LIB_DIR/shim-v.so"
LEGACY_SHIM="$LIB_DIR/claude-termux-shim.so"
LAUNCHER="${CC_BIN_DIR:-$PREFIX/bin}/claude"
RESOLV="$PREFIX/glibc/etc/resolv.conf"
REMOVE_USER_DATA="${REMOVE_USER_DATA:-0}"
FORCE="${FORCE:-0}"
TOTAL=6

step() { printf '\n[%02d/%02d] %s\n' "$1" "$TOTAL" "$2"; }
ok() { printf '        ok: %s\n' "$1"; }
warn() { printf '      warn: %s\n' "$1" >&2; }

remove_file() {
  [ -e "$1" ] || return 0
  if rm -f "$1"; then
    ok "removed $1"
  else
    warn "could not remove $1"
  fi
}

# Backups are expanded by the shell, so the pattern is intentionally unquoted.
remove_backups() {
  for f in $1; do
    remove_file "$f"
  done
}

printf 'Claude Code for Termux - uninstall\n'
printf 'Binary       : %s\n' "$BIN_PATH"
printf 'Syscall shim : %s\n' "$SHIM"
printf 'Launcher     : %s\n' "$LAUNCHER"
printf 'Cache        : %s\n' "$CACHE_DIR"
printf 'User data    : %s\n' "$HOME/.claude (kept unless REMOVE_USER_DATA=1)"
printf 'Prompting    : none (FORCE=%s has no effect)\n' "$FORCE"

step 1 "Removing the patched binary and shim"
remove_file "$SHIM"
remove_backups "$SHIM.bak.*"
remove_file "$LEGACY_SHIM"
remove_backups "$LEGACY_SHIM.bak.*"
remove_file "$BIN_PATH.pre-patch"
remove_file "$BIN_PATH"
remove_backups "$BIN_PATH.bak.*"

step 2 "Removing the launcher"
remove_file "$LAUNCHER"
remove_backups "$LAUNCHER.bak.*"

step 3 "Removing the legacy glibc resolver copy"
if [ -e "$RESOLV.termux-claude-v" ]; then
  remove_file "$RESOLV"
  remove_backups "$RESOLV.bak.*"
  remove_file "$RESOLV.termux-claude-v"
else
  ok "resolver file was not written by the installer; left in place"
fi

step 4 "Removing the cache and clone directory"
if [ -d "$CACHE_DIR" ]; then
  if rm -rf "$CACHE_DIR"; then
    ok "removed $CACHE_DIR"
  else
    warn "could not remove $CACHE_DIR"
  fi
else
  ok "$CACHE_DIR not present"
fi

step 5 "Handling user data"
if [ "$REMOVE_USER_DATA" = "1" ]; then
  if [ -d "$HOME/.claude" ]; then
    if rm -rf "$HOME/.claude"; then
      ok "removed $HOME/.claude"
    else
      warn "could not remove $HOME/.claude"
    fi
  else
    ok "$HOME/.claude not present"
  fi
else
  ok "kept $HOME/.claude (set REMOVE_USER_DATA=1 to delete it)"
fi

step 6 "Checking the result"
if command -v claude >/dev/null 2>&1; then
  warn "claude is still on PATH at $(command -v claude)"
  printf '\nUninstall finished with a leftover command on PATH.\n'
else
  ok "claude is no longer on PATH"
  printf '\nUninstall complete.\n'
fi
printf 'Other binaries in %s were not touched.\n' "${LAUNCHER%/*}"

#!/data/data/com.termux/files/usr/bin/sh
# install-claude-v.sh - install Claude Code for Termux (aarch64)
#
# Installs Claude Code from Anthropic's official release path, verifies the
# download against the signed release manifest, then applies the compatibility
# patches needed to run it on Termux aarch64.
#
# Usage:
#   sh install-claude-v.sh
#
# Environment overrides:
#   VERSION          release version (default below)
#   CC_CACHE_DIR     clone and work directory    (default $HOME/.cache/claude-v)
#   CC_LIB_DIR       directory of patched binary (default $HOME/.local/lib/claude-v)
#   CC_BIN_DIR       directory of the launcher   (default $PREFIX/bin)
#   CC_MIN_FREE_MB   minimum free space in MB    (default 400)
#   CC_RELEASES      release base URL
#
# Manifest JSON keys observed on the live document - do not guess these:
#   top level                 : buildDate, commit, platforms, sdkCompat, version
#   .platforms["linux-arm64"] : binary, checksum, size
# The expected hash and size are read at run time from
# .platforms["linux-arm64"].checksum and .platforms["linux-arm64"].size.
# They are never hardcoded here. POSIX sh only; nothing is piped to a shell.

set -eu

VERSION="${VERSION:-2.1.220}"
RELEASES="${CC_RELEASES:-https://downloads.claude.ai/claude-code-releases}"
TAG="v$VERSION"
PLATFORM="linux-arm64"
MANIFEST_URL="$RELEASES/$VERSION/manifest.json"
SIG_URL="$MANIFEST_URL.sig"
KEY_URL="https://downloads.claude.ai/keys/claude-code.asc"
BIN_URL="$RELEASES/$VERSION/$PLATFORM/claude"
KEY_FPR="31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE"

CACHE_DIR="${CC_CACHE_DIR:-$HOME/.cache/claude-v}"
SRC_DIR="$CACHE_DIR/src"
WORK_DIR="$CACHE_DIR/work"
LIB_DIR="${CC_LIB_DIR:-$HOME/.local/lib/claude-v}"
BIN_PATH="$LIB_DIR/claude"
LAUNCHER="${CC_BIN_DIR:-$PREFIX/bin}/claude"
INTERP="$PREFIX/glibc/lib/ld-linux-aarch64.so.1"
MIN_FREE="${CC_MIN_FREE_MB:-400}"
SETTINGS="$HOME/.claude/settings.json"

GNUPGHOME="$WORK_DIR/gnupg"
export GNUPGHOME

TOTAL=14

step() { printf '\n[%02d/%02d] %s\n' "$1" "$TOTAL" "$2"; }
ok() { printf '        ok: %s\n' "$1"; }
warn() { printf '      warn: %s\n' "$1" >&2; }
die() {
  printf '\nERROR: %s\n' "$1" >&2
  printf 'Installation aborted. Review the messages above before retrying.\n' >&2
  exit 1
}

cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

printf 'Claude Code for Termux\n'
printf 'Target version : %s\n' "$VERSION"
printf 'Platform       : %s\n' "$PLATFORM"
printf 'Install path   : %s\n' "$BIN_PATH"
printf 'Launcher       : %s\n' "$LAUNCHER"

step 1 "Installing packages"
pkg install -y curl git jq gnupg glibc-repo </dev/null \
  || die "pkg install failed; check network access to the Termux mirrors"
# glibc-repo must be installed and its index fetched before the glibc packages
# resolve; apt cannot do both in one transaction.
pkg update -y </dev/null || die "pkg update failed; check network access to the Termux mirrors"
pkg install -y glibc-runner patchelf-glibc </dev/null \
  || die "glibc-runner or patchelf-glibc unavailable; check the glibc-repo package"
for t in curl git jq gpg sha256sum glibc-runner; do
  command -v "$t" >/dev/null 2>&1 || die "Required tool missing after install: $t"
done
ok "curl, git, jq, gpg and sha256sum are available"

step 2 "Removing the deprecated npm package if present"
if command -v npm >/dev/null 2>&1; then
  if npm ls -g --depth=0 2>/dev/null | grep -q '@anthropic-ai/claude-code'; then
    npm uninstall -g @anthropic-ai/claude-code </dev/null >/dev/null 2>&1 \
      || warn "npm could not remove @anthropic-ai/claude-code; continuing"
  else
    ok "deprecated npm package not installed"
  fi
else
  ok "npm not installed, nothing to remove"
fi

step 3 "Confirming release tag $TAG"
REF=""
if command -v gh >/dev/null 2>&1; then
  REF=$(gh api "repos/anthropics/claude-code/git/ref/tags/$TAG" --jq .ref 2>/dev/null || true)
fi
if [ -z "$REF" ]; then
  warn "could not confirm tag $TAG through the GitHub API; continuing"
else
  [ "$REF" = "refs/tags/$TAG" ] || die "Tag mismatch: expected refs/tags/$TAG, got $REF"
  ok "tag $TAG confirmed"
fi

step 4 "Cloning upstream at $TAG"
mkdir -p "$CACHE_DIR"
rm -rf "$SRC_DIR"
git clone --depth=1 --branch "$TAG" \
  https://github.com/anthropics/claude-code.git "$SRC_DIR" </dev/null \
  || die "git clone failed for tag $TAG"

step 5 "Checking the upstream release path marker"
grep -q 'https://claude.ai/install.sh' "$SRC_DIR/README.md" \
  || die "Upstream README no longer references the official release path; it changed"
ok "upstream README still points at the official release path"

step 6 "Verifying the signed release manifest"
mkdir -p "$WORK_DIR" "$GNUPGHOME"
chmod 700 "$GNUPGHOME"
curl -fsSL "$MANIFEST_URL" -o "$WORK_DIR/manifest.json" || die "Could not fetch $MANIFEST_URL"
curl -fsSL "$SIG_URL" -o "$WORK_DIR/manifest.json.sig" || die "Could not fetch $SIG_URL"
curl -fsSL "$KEY_URL" -o "$WORK_DIR/key.asc" || die "Could not fetch $KEY_URL"
gpg --batch --quiet --import "$WORK_DIR/key.asc" 2>"$WORK_DIR/import.log" \
  || die "Could not import the release signing key"
FPR=$(gpg --batch --with-colons --list-keys 2>/dev/null | awk -F: '/^fpr:/ {print $10; exit}')
[ "$FPR" = "$KEY_FPR" ] || die "Signing key fingerprint mismatch: expected $KEY_FPR, got ${FPR:-none}"
ok "signing key fingerprint matches the pinned value"
gpg --batch --verify "$WORK_DIR/manifest.json.sig" "$WORK_DIR/manifest.json" \
  2>"$WORK_DIR/verify.log" || {
  cat "$WORK_DIR/verify.log" >&2
  die "Manifest signature verification failed"
}
cat "$WORK_DIR/verify.log" >&2
grep -q 'Good signature' "$WORK_DIR/verify.log" \
  || die "gpg reported no signature confirmation for the manifest"
ok "manifest signature is good"
EXPECTED_HASH=$(jq -r --arg p "$PLATFORM" '.platforms[$p].checksum // empty' "$WORK_DIR/manifest.json")
EXPECTED_SIZE=$(jq -r --arg p "$PLATFORM" '.platforms[$p].size // empty' "$WORK_DIR/manifest.json")
if [ -z "$EXPECTED_HASH" ]; then
  printf 'Available platform keys: %s\n' \
    "$(jq -r '.platforms | keys | join(", ")' "$WORK_DIR/manifest.json")" >&2
  die "Manifest has no checksum for $PLATFORM"
fi
[ -n "$EXPECTED_SIZE" ] || die "Manifest has no size for $PLATFORM"
ok "manifest publishes checksum and size for $PLATFORM"

step 7 "Downloading the $PLATFORM binary"
AVAIL=$(df -Pk "$HOME" 2>/dev/null | awk 'NR==2 {printf "%d", $4/1024}' || true)
case "$AVAIL" in
  '' | *[!0-9]*)
    warn "free space on $HOME could not be determined; continuing"
    ;;
  *)
    [ "$AVAIL" -ge "$MIN_FREE" ] \
      || die "Only ${AVAIL} MB free on $HOME, need at least ${MIN_FREE} MB"
    ok "${AVAIL} MB free on $HOME"
    ;;
esac
curl -fL "$BIN_URL" -o "$WORK_DIR/claude" || die "Download failed: $BIN_URL"
[ -s "$WORK_DIR/claude" ] || die "Downloaded binary is empty: $BIN_URL"

step 8 "Checking the download against the manifest"
ACTUAL_SIZE=$(wc -c < "$WORK_DIR/claude" | tr -d ' ')
[ "$ACTUAL_SIZE" = "$EXPECTED_SIZE" ] \
  || die "Size mismatch: manifest $EXPECTED_SIZE bytes, file $ACTUAL_SIZE bytes"
ok "size $ACTUAL_SIZE matches the manifest"
ACTUAL_HASH=$(sha256sum "$WORK_DIR/claude" | awk '{print $1}')
[ "$ACTUAL_HASH" = "$EXPECTED_HASH" ] \
  || die "Checksum mismatch: manifest $EXPECTED_HASH, file $ACTUAL_HASH"
ok "SHA256 matches the signed manifest"

step 9 "Installing the verified binary"
mkdir -p "$LIB_DIR"
if [ -e "$BIN_PATH" ]; then
  BAK="$BIN_PATH.bak.$(date +%Y%m%d%H%M%S)"
  cp -p "$BIN_PATH" "$BAK" || die "Could not back up $BIN_PATH to $BAK"
  ok "existing binary backed up to $BAK"
fi
cp "$WORK_DIR/claude" "$BIN_PATH" || die "Could not copy the binary to $BIN_PATH"
chmod 755 "$BIN_PATH"
cp -p "$BIN_PATH" "$BIN_PATH.pre-patch" || die "Could not write $BIN_PATH.pre-patch"
ok "installed $BIN_PATH and its pre-patch copy"

# Rewriting the ELF interpreter changes bytes, so the manifest checksum no
# longer applies to the installed file. The verified copy is kept at
# $BIN_PATH.pre-patch and is never re-hashed after this step.
step 10 "Setting the glibc ELF interpreter"
if [ -x "$PREFIX/glibc/bin/patchelf" ]; then
  glibc-runner "$PREFIX/glibc/bin/patchelf" --set-interpreter "$INTERP" "$BIN_PATH" \
    || die "patchelf from patchelf-glibc failed on $BIN_PATH"
elif command -v patchelf >/dev/null 2>&1; then
  patchelf --set-interpreter "$INTERP" "$BIN_PATH" || die "patchelf failed on $BIN_PATH"
else
  die "No patchelf available; install patchelf-glibc or patchelf"
fi
[ -e "$INTERP" ] || warn "interpreter not found at $INTERP; the launcher will not start"
ok "interpreter set to $INTERP"

step 11 "Providing DNS configuration for glibc"
GLIBC_ETC="$PREFIX/glibc/etc"
RESOLV="$GLIBC_ETC/resolv.conf"
mkdir -p "$GLIBC_ETC"
if [ -r /system/etc/resolv.conf ]; then
  if [ -e "$RESOLV" ]; then
    cp -p "$RESOLV" "$RESOLV.bak.$(date +%Y%m%d%H%M%S)" || warn "could not back up $RESOLV"
  fi
  if cp /system/etc/resolv.conf "$RESOLV"; then
    # The resolver path usually belongs to a glibc package, so record ownership.
    : > "$RESOLV.termux-claude-v"
    ok "wrote $RESOLV"
  else
    warn "could not copy resolv.conf to $RESOLV"
  fi
else
  warn "/system/etc/resolv.conf is not readable; leaving DNS configuration alone"
fi

step 12 "Writing the launcher $LAUNCHER"
mkdir -p "${LAUNCHER%/*}"
if [ -e "$LAUNCHER" ]; then
  cp -p "$LAUNCHER" "$LAUNCHER.bak.$(date +%Y%m%d%H%M%S)" || die "Could not back up $LAUNCHER"
fi
cat > "$LAUNCHER" <<EOF
#!/data/data/com.termux/files/usr/bin/sh
exec glibc-runner "$BIN_PATH" "\$@"
EOF
chmod 755 "$LAUNCHER"
ok "launcher written"

step 13 "Disabling auto-update for the patched install"
mkdir -p "$HOME/.claude"
if [ -f "$SETTINGS" ]; then
  cp -p "$SETTINGS" "$SETTINGS.bak.$(date +%Y%m%d%H%M%S)" || die "Could not back up $SETTINGS"
  jq '.env = ((.env // {}) + {"DISABLE_AUTOUPDATER": "1"})' "$SETTINGS" \
    > "$WORK_DIR/settings.json" || die "$SETTINGS is not valid JSON; fix or remove it and re-run"
  cp "$WORK_DIR/settings.json" "$SETTINGS" || die "Could not write $SETTINGS"
  ok "DISABLE_AUTOUPDATER merged into the existing settings"
else
  printf '%s\n' '{' '  "env": {' '    "DISABLE_AUTOUPDATER": "1"' '  }' '}' > "$SETTINGS"
fi

step 14 "Checking the installed command"
command -v claude >/dev/null 2>&1 || die "claude is not on PATH; check ${LAUNCHER%/*}"
VER_OUT=$("$LAUNCHER" --version 2>&1) || die "claude --version failed: $VER_OUT"
case "$VER_OUT" in
  *"$VERSION"*) ok "claude reports version $VERSION" ;;
  *) die "claude --version returned: $VER_OUT" ;;
esac

printf '\nInstallation complete\n'
printf 'Version : %s\n' "$VERSION"
printf 'Command : claude\n'
printf 'Path    : %s\n' "$LAUNCHER"

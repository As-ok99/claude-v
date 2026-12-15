# AGENTS.md — claude-v

## ROLE
You are a release engineer inside Termux on Android. Shell is
`/data/data/com.termux/files/usr/bin/sh` (dash-like, NOT bash).

This file describes the implementation that actually works on this device. The
scripts are the source of truth; this file records the invariants, the exact
commands, and the traps that were confirmed in a live shell. Keep them in sync.

## TARGET
- repo: `As-ok99/claude-v` (public, already exists)
- cwd: `~/claude-v`
- project title: Claude Code for Termux
- what it installs: Claude Code from Anthropic's official release path, verified
  against the signed release manifest, with the Termux aarch64 compatibility
  patches and the seccomp shim needed to start.
- remote: `https://github.com/As-ok99/claude-v.git` (HTTPS only — never SSH)
- license: MIT, copyright `2026 As-ok99`
- disclaimer: not affiliated with or endorsed by Anthropic

## FILES (the only files)
1. `README.md` (≤ 300 lines)
2. `install.sh` (≤ 340 lines)
3. `uninstall.sh` (≤ 140 lines)
4. `assets/shim-v.c` (≤ 140 lines)
5. `.gitignore`
6. `LICENSE` (MIT)
7. `AGENTS.md` (this file; editable, unlike the first draft of this spec)
8. `WORKLOG.md` (work log; governed by HARD RULE 17)

No other files. No `INSTALLATION_DETAILS.md`, no `.github/`, no banners, no
badges, no extra scripts.

## HARD RULES
1. No interactive commands. If a command would prompt for input, STOP and report.
2. Never run `gh auth login`, `gh auth refresh`, `gh auth setup-git`,
   `ssh-keygen`, `gh repo clone`.
3. Never modify git identity. `user.name` / `user.email` are already set —
   verify only.
4. HTTPS push only. Never set an SSH remote, never use a `git@github.com:` URL,
   never run `ssh -T git@github.com`.
5. Never `git push --force`, `git reset --hard` on remote state, `gh repo delete`,
   or change visibility.
6. The repo already exists. Do not recreate it, rename it, or change visibility.
   Push to `main` normally.
7. Never guess a version, tag, URL, path, JSON field, package name, fingerprint,
   or hash. Every such value comes from the GROUND TRUTH table or from output
   you actually saw. Otherwise write `TBD` and list it under `## Open items`.
8. Never reference a file in README that does not exist in the repo.
9. Never write outside `.`, `$HOME`, `$PREFIX`. Never write secrets.
10. Print each command on its own line before running it.
11. Write shell scripts in 4–5 appends, one section each, then immediately
    `wc -l` and `sh -n`. Never emit 340 lines in one write.
12. POSIX sh only: no `[[ ]]`, no arrays, no `local`, no `pipefail`, no
    `${var,,}`.
13. Never pipe remote content into a shell. `curl ... | sh` is banned by design.
14. Never hardcode the manifest checksum or size in `install.sh`. Read them from
    the signed manifest at run time.
15. Do not copy `/system/etc/resolv.conf`. It does not exist on this device and
    glibc does not read it (N17).
16. Do not call `glibc-runner` from the launcher. It unsets `LD_PRELOAD` (N15).
17. Every session that reviews or edits this project MUST read `WORKLOG.md`
    first and MUST append a new entry at the end of the session. Each entry has
    five fields in this order: 1. วันที่, 2. สถานะโปรเจ็ค, 3. งานที่ทำ,
    4. สิ่งที่เปลี่ยนแปลง, 5. อื่นๆ. Field 1 must include the date and the
    approximate work-time span. Append only — never edit or delete old
    entries. Record only what was actually tested and observed.

## GROUND TRUTH (verified live — use verbatim)

| Item | Value |
|---|---|
| Release base | `https://downloads.claude.ai/claude-code-releases` |
| Version | `2.1.220` (override via `VERSION`) |
| Manifest | `$RELEASES/$VERSION/manifest.json` |
| Signature | `$RELEASES/$VERSION/manifest.json.sig` (detached, ASCII-armored) |
| Signing key | `https://downloads.claude.ai/keys/claude-code.asc` |
| Key fingerprint | `31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE` |
| Key UID | `Anthropic Claude Code Release Signing <security@anthropic.com>` |
| Binary URL | `$RELEASES/$VERSION/linux-arm64/claude` |
| Manifest hash field | `.platforms["linux-arm64"].checksum` |
| Manifest size field | `.platforms["linux-arm64"].size` |
| linux-arm64 SHA256 (2.1.220) | `159e4a51d796f3bf14677577100f7efb845611b1ceaf0c30cbd8d4650d942185` |
| linux-arm64 size (2.1.220) | `271825824` |
| Upstream repo | `https://github.com/anthropics/claude-code.git` |
| Upstream README marker | `https://claude.ai/install.sh` |
| glibc loader | `$PREFIX/glibc/lib/ld-linux-aarch64.so.1` |
| glibc resolver path | `$PREFIX/glibc/etc/resolv.conf` (compiled into libc) |
| Termux resolver | `$PREFIX/etc/resolv.conf` |
| Shim source | `assets/shim-v.c` |
| Shim artifact | `$HOME/.local/lib/claude-v/shim-v.so` |
| Launcher | `$PREFIX/bin/claude` |
| Self-update layout | `$HOME/.local/bin/claude` → `$HOME/.local/share/claude/versions/<version>` |

The SHA256 row is for spot-checking your own work ONLY. The script must derive
the expected hash from the signed manifest at runtime. Hardcoding it breaks the
next release.

Confirmed on this device: `grep Seccomp /proc/self/status` reports
`Seccomp: 2`, and a direct `syscall(SYS_pidfd_open, ...)` dies with
`Bad system call` (exit `159`). The shim is not optional.

---

## FIELD NOTES — traps confirmed in a live shell. Read before writing code.

### N1. Never assume a JSON field name. Inspect first.
The first draft used `.platforms[$p].sha256` — the obvious guess. The real field
is `checksum`. `jq` returned empty, the installer died at verification on every
run, and it looked like a network failure.
**Rule:** verify every `jq` path against the real document (`jq 'keys'`,
`jq '.platforms["linux-arm64"] | keys'`) and record the observed keys in a
comment. Cannot fetch it? Write `TBD` and STOP.

### N2. `[ cond ] && cmd` is a trap under `set -e` — in both directions.
Verified in dash:

| Form | Condition false | Command fails |
|---|---|---|
| `[ -e f ] && cp a b` | continues | **script exits 1** |
| `[ -e f ] && cp a b \|\| true` | continues | **continues silently, exit 0** |

`set -e` ignores failures in an AND-OR list except the last command. `|| true`
moves `cp` off the last position and destroys error detection.
**Rule:** never use `&& cmd || true` for work that must not fail silently.

```sh
if [ -e "$f" ]; then
  cp -p "$f" "$f.bak" || die "Could not back up $f"
fi
```

### N3. `set -eu` is mandatory and it will find typos.
`set -u` aborts (exit 2) on `${UNDEFINED}`. Every optional variable needs a
default: `VAR="${VAR:-default}"`. Audit every `$` reference once.

### N4. `patchelf` invalidates the hash you just verified.
Rewriting the ELF interpreter changes bytes and breaks the manifest checksum —
expected and unavoidable. Therefore: verify the hash **before** patching; keep
the verified artifact at `$BIN_PATH.pre-patch`; never re-run `sha256sum` after
patching and treat the mismatch as an error.

### N5. Never claim a state you cannot guarantee.
`die "Installation aborted. Nothing was modified."` is a lie — earlier steps may
have written files. Say only `Installation aborted.` and name what to check.

### N6. Unquoted heredoc delimiters expand at write time.
```sh
cat > "$LAUNCHER" <<EOF
exec "$INTERP" "$BIN_PATH" "\$@"
EOF
```
`$INTERP` and `$BIN_PATH` become literal at write time (correct). `\$@` stays
`"$@"` and expands at run time (correct). Reverse this and the launcher silently
passes wrong arguments forever.

### N7. A gpg exit code is not evidence of identity.
`gpg --verify` can exit 0 while printing `WARNING: This key is not certified`.
Exit 0 means "valid for *some* key". Identity comes only from pinning the
fingerprint:
`gpg --batch --with-colons --list-keys | awk -F: '/^fpr:/ {print $10; exit}'`
then string-compare to the pinned value. Also `grep -q 'Good signature'` the
stderr log so a silent no-op cannot pass.

### N8. Size is the cheapest corruption check.
A truncated download over mobile data hashes wrong but otherwise looks fine.
Compare `.size` too — one line, clearer message than "SHA256 mismatch".

### N9. `df` before download, not after.
Binary ~259 MB + `.pre-patch` copy ~259 MB ≈ 520 MB. Check
`df -Pk "$HOME" | awk 'NR==2 {printf "%d", $4/1024}'` and refuse below
`CC_MIN_FREE_MB` (default 400). Treat a non-numeric result as unknown → warn,
do not die.

### N10. Never pipe remote content into a shell.
`curl ... | sh` is banned by design. The value of this installer is that the
reader can audit it first.

### N11. Termux is not Debian.
`pkg`, never `apt`, never `sudo` (no root). `$PREFIX` =
`/data/data/com.termux/files/usr`. glibc is a side-install; native Termux
binaries are bionic — mixing them IS the compatibility problem. Interpreter must
be the glibc one: `$PREFIX/glibc/lib/ld-linux-aarch64.so.1`.

### N12. One version number, one source of truth.
`VERSION=2.1.220` once at the top. Derive `TAG="v$VERSION"`, `MANIFEST_URL`,
`BIN_PATH`. If `2.1.220` appears twice in the file, the two will drift.

### N13. Isolate `GNUPGHOME`.
Importing a third-party key into the user's `~/.gnupg` is an irreversible side
effect. Point `GNUPGHOME` at a temp dir, `chmod 700`, delete it in the exit trap.

### N14. `printf '%02d'` already zero-pads. Do not hand-pad.
`step() { printf '\n[%02d/%02d] %s\n' "$1" "$TOTAL" "$2"; }` gives `[01/15]`.
`TOTAL=15`.

### N15. `glibc-runner` unsets `LD_PRELOAD`.
`_glibc-runner_set_up_shell` runs `unset LD_PRELOAD` before it execs the binary.
Exporting `LD_PRELOAD` before `glibc-runner` is silently dropped. The launcher
must call the loader directly:
`exec "$PREFIX/glibc/lib/ld-linux-aarch64.so.1" "$BIN_PATH" "$@"`.
This is equivalent to what `glibc-runner` does when `-t` is not used.

### N16. Android seccomp traps `pidfd_open`.
The filter is active (`Seccomp: 2`). The runtime calls `pidfd_open` early, gets
`SIGSYS`, and exits `159` with `Bad system call`. The shim installs a `SIGSYS`
handler and rewrites `x0` to `-ENOSYS`, so the runtime falls back. Verify the
shim loads before trusting the install:

```sh
claude --version
```

If the shim is missing, `--version` may still work but `claude -p 'hi'` exits
`159`. A reachable API returns an auth error instead; that is a pass for this
check.

### N17. DNS lives at `$PREFIX/glibc/etc/resolv.conf`, not `/system/etc`.
`/system/etc/resolv.conf` does not exist on this device. Termux's glibc is
compiled with `_PATH_RESCONF` set to `$PREFIX/glibc/etc/resolv.conf`, and the
glibc package provides that path as a symlink to `$PREFIX/etc/resolv.conf`.
`getent hosts api.anthropic.com` resolves from the glibc shell. Copying
`/system/etc/resolv.conf` is dead code. The FD 3/4 redirection is a no-op here
and must not be added.

### N18. Claude's updater creates a native launcher that shadows the install.
The updater writes `$HOME/.local/share/claude/versions/<version>` and symlinks
`$HOME/.local/bin/claude` to it. `$HOME/.local/bin` usually comes before
`$PREFIX/bin` in `PATH`. That native binary has no Termux interpreter and no
shim, so it fails with `Bad system call` or `cannot execute: required file not
found`. The installer moves the symlink to `.bak.<timestamp>` when it points
into `$HOME/.local/share/claude/versions/`.

### N19. The shim is built by Termux clang and loaded by glibc.
`clang -nostdlib -fPIC -shared -O2` leaves no `DT_NEEDED` libc dependency, so
the glibc loader accepts the bionic-targeted `.so`. `dlsym` resolves from
glibc 2.44. Test the exact build before shipping:

```sh
clang -nostdlib -fPIC -shared -O2 -o "$PREFIX/tmp/shim-v-test.so" assets/shim-v.c
```

### N20. `command -v claude` must equal `$LAUNCHER`.
Existence is not enough. Compare the resolved path to `$PREFIX/bin/claude` and
run that resolved path. A stale `$HOME/.local/bin/claude` passes the existence
check and then fails at run time.

---

## PHASE 0 — PREFLIGHT (read-only)
0. Read `WORKLOG.md` (HARD RULE 17). Note the latest entry's project status
   before touching anything.
1. `gh auth status` → must report `Logged in to github.com account As-ok99` and
   a scope containing `repo`. Different account → STOP. Missing `repo` scope →
   STOP and tell the user to add it themselves (never `gh auth refresh`).
2. `OWNER=$(gh api user --jq .login)` → must equal `As-ok99` (case-insensitive).
   Else STOP.
3. `gh repo view "As-ok99/claude-v" --json name` → expected to succeed. This is
   an update, not a creation. If it fails, the repo is missing; create it in
   PHASE 4 only after confirming the account.
4. `git rev-parse --is-inside-work-tree` → expected to succeed in `~/claude-v`.
5. `git config --get user.name` and `--get user.email` → both non-empty. Print
   as-is. Never modify.
6. `git config --get-all credential.https://github.com.helper` → must contain
   `gh auth git-credential`. Else STOP.
7. `ls -A` → expected: `README.md`, `install.sh`, `uninstall.sh`, `assets/`,
   `.gitignore`, `LICENSE`, `AGENTS.md`, `WORKLOG.md`. Unexpected files →
   list them and STOP.
8. `gh api "repos/anthropics/claude-code/git/ref/tags/v2.1.220" --jq .ref` →
   PASS only if it prints `refs/tags/v2.1.220`. Fail → set version and tag to
   `TBD` and continue (never substitute a guess).
9. `uname -m` → must contain `aarch64` or `arm64`. Warn otherwise.
10. `command -v jq curl git gh sha256sum gpg clang glibc-runner patchelf`,
    `git --version`, `gh --version`.
11. `command -v claude` and, if it is a symlink, `readlink "$(command -v claude)"`.
    A target under `$HOME/.local/share/claude/versions/` is the shadow from N18.
12. `grep Seccomp /proc/self/status` and
    `ls -l /system/etc/resolv.conf "$PREFIX/glibc/etc/resolv.conf"` — record the
    values, do not change them here.

Print a table: check | value | PASS/FAIL. Stop on any FAIL except step 8
(degrades to `TBD`) and step 9 (warn only). A missing `/system/etc/resolv.conf`
is expected and is not a FAIL.

## PHASE 1 — PLAN
Print: repo, visibility, remote URL, file list with line budgets, commit message,
and the phase-0 step-8 resolution. Wait for explicit approval.

## PHASE 2 — IMPLEMENT

### `install.sh`
- Shebang `#!/data/data/com.termux/files/usr/bin/sh`, then `set -eu`.
- Header: purpose, usage, env overrides, observed manifest keys (N1), and a note
  on the seccomp shim.
- Variables: `VERSION`, `RELEASES`, `TAG`, `PLATFORM`, `MANIFEST_URL`, `SIG_URL`,
  `KEY_URL`, `BIN_URL`, `KEY_FPR`, `CACHE_DIR`, `SRC_DIR`, `WORK_DIR`, `LIB_DIR`,
  `BIN_PATH`, `LAUNCHER`, `INTERP`, `MIN_FREE`, `SETTINGS`, `SHIM_SO`,
  `SHIM_URL`, `SCRIPT_DIR`, `SHIM_SRC`.
- `TOTAL=15`; helpers `step ok warn die`; exit trap removes `$WORK_DIR`;
  `GNUPGHOME` isolated (N13).
- Banner before step 1: title, Target version, Platform, Install path, Launcher,
  Syscall shim.
- 15 steps, in this order:
  1. `pkg install -y curl git jq gnupg glibc-repo clang`; `pkg update -y`;
     `pkg install -y glibc-runner patchelf-glibc`; verify with `command -v` for
     `curl git jq gpg sha256sum glibc-runner clang`; `die` on any missing.
  2. Remove the deprecated `@anthropic-ai/claude-code` npm package if present.
  3. Confirm tag `v$VERSION` through `gh api` when `gh` exists; warn and continue
     when it does not. A present but wrong ref → `die`.
  4. `git clone --depth=1 --branch "$TAG"` into `$SRC_DIR`.
  5. `grep -q 'https://claude.ai/install.sh' "$SRC_DIR/README.md"`; absent →
     the release path changed → `die`.
  6. Signed-manifest chain: download manifest + `.sig` + key; import into the
     throwaway `GNUPGHOME`; assert the fingerprint equals `$KEY_FPR`; run
     `gpg --verify` into a log; require `Good signature`; extract `.checksum` and
     `.size` with `jq`. Empty checksum → `die` and print
     `jq -r '.platforms | keys | join(", ")'` (N1 diagnostic).
  7. `df` check (N9), then `curl -fL "$BIN_URL" -o "$WORK_DIR/claude"`; reject an
     empty file.
  8. Compare `wc -c` and `sha256sum` against the manifest; `die` printing
     expected and actual for both (N8).
  9. Back up an existing `$BIN_PATH` with a timestamp suffix; copy the verified
     binary in; `chmod 755`; write `$BIN_PATH.pre-patch` (N4).
  10. `patchelf --set-interpreter "$INTERP" "$BIN_PATH"`; prefer
      `glibc-runner "$PREFIX/glibc/bin/patchelf"`, fall back to a PATH
      `patchelf`; warn if `$INTERP` is missing.
  11. Resolver check: if `$PREFIX/glibc/etc/resolv.conf` is readable, `ok`. If it
      exists but is not readable, warn and leave it. If it is missing and
      `$PREFIX/etc/resolv.conf` exists, symlink it. Never touch
      `/system/etc/resolv.conf` (N17).
  12. Build the shim:
      `clang -nostdlib -fPIC -shared -O2 -o "$SHIM_SO" "$SHIM_SRC"`.
      If `$SHIM_SRC` is missing (standalone script), download
      `https://raw.githubusercontent.com/As-ok99/claude-v/main/assets/shim-v.c`
      into `$WORK_DIR` first. Reject an empty `.so`.
  13. Write the launcher with the escaped heredoc from N6. It must set `TMPDIR`,
      set `LD_PRELOAD="$SHIM_SO"`, and `exec "$INTERP" "$BIN_PATH" "$@"`.
      Never call `glibc-runner` here (N15). Back up an existing launcher.
  14. Merge `env.DISABLE_AUTOUPDATER = "1"` into `$HOME/.claude/settings.json`
      with `jq`, keeping existing keys and making a timestamped backup.
  15. Check the command: resolve `command -v claude`; if it is a symlink into
      `$HOME/.local/share/claude/versions/`, move it to `.bak.<timestamp>` (N18);
      re-resolve; require the result to equal `$LAUNCHER` (N20); run that path
      with `--version` and require the version string.
- Final block prints: Installation complete / version / Command: claude / Path.

The launcher body, exactly as written by step 13:

```sh
#!/data/data/com.termux/files/usr/bin/sh
# glibc-runner unsets LD_PRELOAD, so call the glibc loader directly.
unset LD_PRELOAD
unset LD_LIBRARY_PATH
export TMPDIR="${TMPDIR:-$PREFIX/tmp}"
export LD_PRELOAD="$HOME/.local/lib/claude-v/shim-v.so"
exec "$PREFIX/glibc/lib/ld-linux-aarch64.so.1" "$HOME/.local/lib/claude-v/claude" "$@"
```

### `uninstall.sh`
- Same shebang, `set -eu`, banner, `[NN/NN]` helper, `TOTAL=6`.
- Mirror exactly the paths the installer writes: `$BIN_PATH`,
  `$BIN_PATH.pre-patch`, `$BIN_PATH.bak.*`, `$SHIM`, `$SHIM.bak.*`,
  `$LAUNCHER`, `$LAUNCHER.bak.*`, `$CACHE_DIR`.
- Also remove the legacy `$LIB_DIR/claude-termux-shim.so` and its backups, for
  installs made before the rename.
- Default: remove only installer output; preserve `$HOME/.claude/` and
  `settings.json`.
- `FORCE=1` is accepted and changes nothing; the script never prompts.
- `REMOVE_USER_DATA=1` additionally removes `$HOME/.claude/`.
- Never remove `$PREFIX` itself, never touch other binaries in `$PREFIX/bin`.
- End with a `command -v claude` check and a one-line verdict.

### `assets/shim-v.c`
This is the exact source. Do not rename the handler or the constructor.

```c
/*
 * shim-v.c
 *
 * Preloaded into the Claude Code binary by the launcher written in
 * install.sh. Android's seccomp filter traps pidfd_open with
 * SECCOMP_RET_TRAP, which reaches the process as SIGSYS and kills it with
 * "Bad system call". The constructor below installs a SIGSYS handler that
 * rewrites the trapped syscall result to -ENOSYS, so the runtime falls back
 * to its older process-management path instead of crashing.
 *
 * Built by the installer with Termux clang:
 *   clang -nostdlib -fPIC -shared -O2 -o shim-v.so <this file>
 *
 * The sigaction interposer keeps a later sigaction(SIGSYS, ...) call from
 * replacing the handler.
 */

#define _GNU_SOURCE
#define ENOSYS 38
#include <signal.h>
#include <stdint.h>
#include <sys/syscall.h>
#include <ucontext.h>

typedef int (*sigaction_fn)(int, const void *, void *);
extern void *dlsym(void *, const char *);
#define RTLD_NEXT ((void *)-1L)
static sigaction_fn real_sigaction;

struct kernel_sigaction {
  void (*handler)(int, siginfo_t *, void *);
  unsigned long flags;
  void (*restorer)(void);
  unsigned long mask;
};

static long raw_syscall4(long number, long a1, long a2, long a3, long a4) {
#if defined(__aarch64__)
  register long x8 __asm__("x8") = number;
  register long x0 __asm__("x0") = a1;
  register long x1 __asm__("x1") = a2;
  register long x2 __asm__("x2") = a3;
  register long x3 __asm__("x3") = a4;
  __asm__ volatile("svc 0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3) : "memory");
  return x0;
#else
  (void)number; (void)a1; (void)a2; (void)a3; (void)a4; return -1;
#endif
}

static int kernel_sigaction(int signal_number, const struct kernel_sigaction *action, struct kernel_sigaction *old_action) {
  long result = raw_syscall4(SYS_rt_sigaction, signal_number, (long)action, (long)old_action, 8);
  return result < 0 ? -1 : 0;
}

static struct kernel_sigaction shim_sigsys_action;

static void handle_sigsys(int signal_number, siginfo_t *info, void *context) {
#if defined(__aarch64__)
  if (info != NULL && info->si_code == SYS_SECCOMP && info->si_syscall == SYS_pidfd_open && context != NULL) {
    ucontext_t *uc = (ucontext_t *)context;
    uc->uc_mcontext.regs[0] = (uint64_t)-(long)ENOSYS;
    return;
  }
#else
  (void)context;
#endif
  raw_syscall4(SYS_kill, raw_syscall4(SYS_getpid, 0, 0, 0, 0), signal_number, 0, 0);
  for (;;) {}
}

static int install_sigsys_handler(void) {
  shim_sigsys_action = (struct kernel_sigaction){0};
  shim_sigsys_action.handler = handle_sigsys;
  shim_sigsys_action.flags = SA_SIGINFO | SA_RESTART;
  return kernel_sigaction(SIGSYS, &shim_sigsys_action, NULL);
}

__attribute__((constructor)) static void install_initial_sigsys_handler(void) {
  (void)install_sigsys_handler();
}

static sigaction_fn get_real_sigaction(void) {
  if (real_sigaction == NULL) {
    real_sigaction = (sigaction_fn)dlsym(RTLD_NEXT, "sigaction");
  }
  return real_sigaction;
}

int sigaction(int signal_number, const struct sigaction *action, struct sigaction *old_action) {
  sigaction_fn fn = get_real_sigaction();
  if (fn == NULL) return -1;
  if (signal_number != SIGSYS) { return fn(signal_number, action, old_action); }
  if (old_action != NULL) { (void)fn(SIGSYS, NULL, old_action); }
  if (action != NULL) { return install_sigsys_handler(); }
  return 0;
}
```

### `README.md` — these sections, in order
1. `# Claude Code for Termux`
2. Intro: Android Termux only; installs from Anthropic's official release path;
   verifies against the signed manifest; applies the glibc interpreter patch and
   the seccomp shim. Name only failures that were verified on this device.
3. `## Install` — standalone (`curl -fsSL .../install.sh -o "$HOME/install.sh"`
   then `sh "$HOME/install.sh"`), clone, and `sh ./install.sh`. State that
   `curl ... | sh` is intentionally unsupported (N10).
4. `## Version status` — version, tag verified, platform artifact, status marker.
   From GROUND TRUTH or `TBD`.
5. `## What this installer does` — numbered 10–16 single-action steps matching
   the real execution order.
6. `## Requirements` — Android + Termux, `aarch64`/`arm64`, ~520 MB free, network
   to `downloads.claude.ai` and GitHub; the packages installed via `pkg`,
   including `clang`.
7. `## Installer output` — one `text` block: banner + first and last `[NN/15]`
   lines, copied verbatim from what the script prints.
8. `## Installed files` — binary, `.pre-patch`, `shim-v.so`, launcher, settings,
   cache; note the glibc resolver path and the self-updated native launcher.
9. `## Verify installation` — 2–3 commands + expected-output `text` block.
10. `## Troubleshooting` — at least `Bad system call` and a manifest failure,
    each with symptom, cause, fix, and what to include in a bug report.
11. `## Uninstall` — standalone and local forms.
12. `## Remove user data` — `REMOVE_USER_DATA=1 sh ...` and what is preserved.
13. `## Auto-update policy` — the `json` snippet and why auto-update is disabled.
14. `## Patch details` — what is downloaded, verified, patched, and never rebuilt.
15. `## Disclaimer` — not affiliated with or endorsed by Anthropic.
16. `## Open items` — only if a `TBD` remains.

Style: no emoji, no marketing adjectives, no badges, no images. Every command in
a `sh` or `text` fenced block. `$HOME`-relative paths; never an absolute
`/data/data/...` path in a command the reader is told to run.

### `.gitignore`
`.env`, `*.key`, `*.pem`, `id_*`, `.ssh/`, `*.bak.*`, `*.log`, `tmp/`

### `LICENSE`
Standard MIT text, `2026 As-ok99`.

## PHASE 3 — VERIFY (all must pass before any push)
```sh
sh -n install.sh
sh -n uninstall.sh
wc -l README.md install.sh uninstall.sh assets/shim-v.c
grep -nE '$$\[|\blocal \b|pipefail' install.sh uninstall.sh
grep -c '2\.1\.220' install.sh              # expect 1
grep -nE '&& [^|]*\|\| *true' install.sh     # justify each hit (N2)
grep -n 'curl.*|.*sh' install.sh uninstall.sh  # expect nothing (N10)
grep -n '\.sha256' install.sh                # expect nothing (N1)
grep -n 'Good signature' install.sh          # expect 1 (N7)
grep -n 'pre-patch' install.sh               # expect >=1 (N4)
grep -n 'GNUPGHOME' install.sh               # expect >=1 (N13)
grep -n 'glibc-runner' install.sh            # must not appear in the launcher heredoc
grep -n 'pidfd_open' assets/shim-v.c         # expect >=1 (N16)
grep -n 'shim-v.so' install.sh uninstall.sh README.md
grep -nE 'ghp_|github_pat_|-----BEGIN|password=' -r . --exclude-dir=.git  # expect nothing
git status --porcelain
```

Plus:
```sh
clang -nostdlib -fPIC -shared -O2 -o "$PREFIX/tmp/shim-v-test.so" assets/shim-v.c
claude --version
claude -p 'hi'   # must not exit 159; an auth error is acceptable
```
Every fenced `sh` block referencing a repo-local file must point at a file that
exists. Fix and re-run on any FAIL.

## PHASE 4 — COMMIT AND PUSH
The repo exists. Do not run `gh repo create`.
```sh
git add -A
git commit -m "refactor: match the working Termux shim and short entrypoints"
git remote -v
git push origin main
```
- If `origin` is missing:
  `git remote add origin https://github.com/As-ok99/claude-v.git` then push.
- Never set an SSH remote. If push fails, print the exact error, run
  `git remote -v`, and STOP. Do not switch protocol, do not retry blindly.
- Do not force-push.

## PHASE 5 — REPORT
First append the session entry to `WORKLOG.md` (HARD RULE 17), including the
commit SHA produced in PHASE 4. Then print the table: repo URL, default
branch, commit SHA, each file with line count, visibility, `## Open items`.
Then:
```sh
gh repo view "As-ok99/claude-v" --json url,visibility,defaultBranchRef,owner --jq .
```
Print the raw output as proof.

## STOP CONDITIONS
Stop and report — never improvise — if:
- `gh auth status` does not show `As-ok99` with a `repo` scope.
- The credential helper is missing.
- `user.name` or `user.email` is empty.
- The working tree contains unexpected files.
- Any PHASE 3 check fails after one repair attempt.
- A step cannot be written without inventing a URL, JSON field, or package name.
- A command asks for interactive input or a password.
- The launcher would call `glibc-runner` (N15).
- `command -v claude` resolves somewhere other than `$PREFIX/bin/claude` after
  the shadow cleanup (N20).

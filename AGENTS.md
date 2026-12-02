# AGENTS.md — claude-v

## ROLE
You are a release engineer inside Termux on Android. Shell is `/data/data/com.termux/files/usr/bin/sh` (dash-like, NOT bash).
You are a small, low-capability model. Execute PHASE 0 → PHASE 5 in order. Do not add files, features, or prose beyond this spec.

## TARGET (locked — do not change)
- repo: `As-ok99/claude-v`  (visibility: public)
- cwd: `~/claude-v` (already exists, currently empty)
- project title: Claude Code for Termux
- what it installs: Installs Claude Code from Anthropic's official release path, verifies it against the signed release manifest, then applies the compatibility patches required to run it on Termux aarch64.
- remote: `https://github.com/As-ok99/claude-v.git`  (HTTPS only — never SSH)
- license: MIT, copyright `2026 As-ok99`
- disclaimer: not affiliated with or endorsed by Anthropic

## FILES TO CREATE (exactly 5 — nothing else)
1. `README.md` (≤ 300 lines)
2. `install-claude-v.sh` (140–260 lines, hard cap 260)
3. `uninstall-claude-v.sh` (80–140 lines)
4. `.gitignore`
5. `LICENSE` (MIT)

`AGENTS.md` already exists. Commit it as-is. Never modify or regenerate it.
Do NOT create: `AGENTS.md` (new), `INSTALLATION_DETAILS.md`, `.github/`, banner images, badges, docs, or extra scripts.

## HARD RULES
1. No interactive commands. If a command would prompt for input, STOP and report.
2. Never run `gh auth login`, `gh auth refresh`, `gh auth setup-git`, `ssh-keygen`, `gh repo clone`.
3. Never modify git identity. `user.name` / `user.email` are already set — verify only.
4. HTTPS push only. Never set an SSH remote, never use a `git@github.com:` URL, never run `ssh -T git@github.com`.
5. Never `git push --force`, `git reset --hard` on remote state, `gh repo delete`, or change visibility.
6. If `As-ok99/claude-v` already exists on GitHub, STOP. Report the URL. Do not push, rename, or retry.
7. Never guess a version, tag, URL, path, JSON field, package name, fingerprint, or hash. Every such value comes from the GROUND TRUTH table or from output you actually saw. Otherwise write `TBD` and list it under `## Open items`.
8. Never reference a file in README that does not exist in the repo.
9. Never write outside `.`, `$HOME`, `$PREFIX`. Never write secrets.
10. Print each command on its own line before running it.
11. Write shell scripts in 4–5 appends, one section each, then immediately `wc -l` and `sh -n`. Never emit 260 lines in one write.
12. POSIX sh only: no `[[ ]]`, no arrays, no `local`, no `pipefail`, no `${var,,}`.

## GROUND TRUTH (verified live 2026-12-02 — use verbatim)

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

The SHA256 row is for spot-checking your own work ONLY. The script must derive the expected hash from the signed manifest at runtime. Hardcoding it breaks the next release.

---

## FIELD NOTES — traps confirmed in a live shell. Read before writing code.

### N1. Never assume a JSON field name. Inspect first.
The first draft used `.platforms[$p].sha256` — the obvious guess. The real field is `checksum`. `jq` returned empty, the installer died at verification on every run, and it looked like a network failure.
**Rule:** verify every `jq` path against the real document (`jq 'keys'`, `jq '.platforms["linux-arm64"] | keys'`) and record the observed keys in a comment. Cannot fetch it? Write `TBD` and STOP.

### N2. `[ cond ] && cmd` is a trap under `set -e` — in both directions.
Verified in dash:

| Form | Condition false | Command fails |
|---|---|---|
| `[ -e f ] && cp a b` | continues | **script exits 1** |
| `[ -e f ] && cp a b \|\| true` | continues | **continues silently, exit 0** |

`set -e` ignores failures in an AND-OR list except the last command. `|| true` moves `cp` off the last position and destroys error detection.
**Rule:** never use `&& cmd || true` for work that must not fail silently.

```sh
if [ -e "$f" ]; then
  cp -p "$f" "$f.bak" || die "Could not back up $f"
fi
```

### N3. `set -eu` is mandatory and it will find typos.
`set -u` aborts (exit 2) on `${UNDEFINED}`. Every optional variable needs a default: `VAR="${VAR:-default}"`. Audit every `$` reference once.

### N4. `patchelf` invalidates the hash you just verified.
Rewriting the ELF interpreter changes bytes and breaks the manifest checksum — expected and unavoidable. Therefore: verify the hash **before** patching; keep the verified artifact at `$BIN_PATH.pre-patch`; never re-run `sha256sum` after patching and treat the mismatch as an error.

### N5. Never claim a state you cannot guarantee.
`die "Installation aborted. Nothing was modified."` is a lie — earlier steps may have written files. Say only `Installation aborted.` and name what to check.

### N6. Unquoted heredoc delimiters expand at write time.
```sh
cat > "$LAUNCHER" <<EOF
exec glibc-runner "$BIN_PATH" "\$@"
EOF
```
`$BIN_PATH` becomes literal at write time (correct). `\$@` stays `"$@"` and expands at run time (correct). Reverse this and the launcher silently passes wrong arguments forever.

### N7. A gpg exit code is not evidence of identity.
`gpg --verify` can exit 0 while printing `WARNING: This key is not certified`. Exit 0 means "valid for *some* key". Identity comes only from pinning the fingerprint:
`gpg --batch --with-colons --list-keys | awk -F: '/^fpr:/ {print $10; exit}'` then string-compare to the pinned value. Also `grep -q 'Good signature'` the stderr log so a silent no-op cannot pass.

### N8. Size is the cheapest corruption check.
A truncated download over mobile data hashes wrong but otherwise looks fine. Compare `.size` too — one line, clearer message than "SHA256 mismatch".

### N9. `df` before download, not after.
Binary ~259 MB + `.pre-patch` copy ~259 MB ≈ 520 MB. Check `df -Pk "$HOME" | awk 'NR==2 {printf "%d", $4/1024}'` and refuse below `CC_MIN_FREE_MB` (default 400). Treat a non-numeric result as unknown → warn, do not die.

### N10. Never pipe remote content into a shell.
`curl ... | sh` is banned by design. The value of this installer is that the reader can audit it first.

### N11. Termux is not Debian.
`pkg`, never `apt`, never `sudo` (no root). `$PREFIX` = `/data/data/com.termux/files/usr`. glibc is a side-install; native Termux binaries are bionic — mixing them IS the compatibility problem. Interpreter must be the glibc one: `$PREFIX/glibc/lib/ld-linux-aarch64.so.1`.

### N12. One version number, one source of truth.
`VERSION=2.1.220` once at the top. Derive `TAG="v$VERSION"`, `MANIFEST_URL`, `BIN_PATH`. If `2.1.220` appears twice in the file, the two will drift.

### N13. Isolate `GNUPGHOME`.
Importing a third-party key into the user's `~/.gnupg` is an irreversible side effect. Point `GNUPGHOME` at a temp dir, `chmod 700`, delete it in the exit trap.

### N14. `printf '%02d'` already zero-pads. Do not hand-pad.
`step() { printf '\n[%02d/%02d] %s\n' "$1" "$TOTAL" "$2"; }` gives `[01/14]`. `TOTAL=14`.

---

## PHASE 0 — PREFLIGHT (read-only)
1. `gh auth status` → must report `Logged in to github.com account As-ok99` and a scope containing `repo`. Different account → STOP. Missing `repo` scope → STOP and tell the user to add it themselves (never `gh auth refresh`).
2. `OWNER=$(gh api user --jq .login)` → must equal `As-ok99` (case-insensitive). Else STOP.
3. `gh repo view "As-ok99/claude-v" --json name` → if it succeeds, the repo exists: STOP, print URL.
4. `git rev-parse --is-inside-work-tree` → if it succeeds, a repo already exists here: STOP.
5. `git config --get user.name` and `--get user.email` → both non-empty. Print as-is. Never modify.
6. `git config --get-all credential.https://github.com.helper` → must contain `gh auth git-credential`. Else STOP.
7. `ls -A` → confirm the working tree is empty except `AGENTS.md`. If other files exist, list them and STOP.
8. `gh api "repos/anthropics/claude-code/git/ref/tags/v2.1.220" --jq .ref` → PASS only if it prints `refs/tags/v2.1.220`. Fail → set version and tag to `TBD` and continue (never substitute a guess).
9. `uname -m` → must contain `aarch64` or `arm64`. Warn otherwise.
10. `command -v jq curl git gh sha256sum gpg`, `git --version`, `gh --version`.

Print a table: check | value | PASS/FAIL. Stop on any FAIL except step 8 (degrades to `TBD`) and step 9 (warn only).

## PHASE 1 — PLAN
Print: repo, visibility, remote URL, file list with line budgets, commit message, and the phase-0 step-8 resolution. Wait for explicit approval.

## PHASE 2 — SCAFFOLD (local files only, no network)

### `install-claude-v.sh`
- Shebang `#!/data/data/com.termux/files/usr/bin/sh`, then `set -eu`.
- Header comment: purpose, usage, env overrides, and the observed manifest keys from N1.
- Variables (single source of truth, N12), `TOTAL=14`, helpers `step ok warn die` (N14), exit trap that removes the work dir, `GNUPGHOME` isolated (N13).
- Banner before step 1: title, Target version, Platform, Install path, Launcher.
- 14 steps in this order:
  1. `pkg install -y curl git jq gnupg glibc-runner patchelf-glibc`; verify with `command -v` for `curl git jq gpg sha256sum`; `die` on any missing.
  2. Remove deprecated `@anthropic-ai/claude-code` npm package if present.
  3. Confirm tag `v$VERSION` via GitHub API; assert `.ref == "refs/tags/v$VERSION"`.
  4. `git clone --depth=1 --branch "$TAG"` into the cache dir.
  5. `grep` upstream README for `https://claude.ai/install.sh`; absent → release path changed → `die`.
  6. Signed-manifest chain: download manifest + `.sig` + key; import; assert fingerprint == pinned; `gpg --verify` → log stderr → require `Good signature`; extract `.checksum` and `.size` via `jq`. Empty checksum → `die` and print `jq -r '.platforms | keys | join(", ")'` (N1 as a diagnostic).
  7. `df` check (N9), then `curl -fL` the binary; reject empty output.
  8. Compare SHA256 **and** size; `die` printing expected vs actual for both (N8).
  9. Back up an existing `$BIN_PATH` with timestamp suffix; move binary in; `chmod 755`; make the `.pre-patch` copy (N4).
  10. `patchelf --set-interpreter "$PREFIX/glibc/lib/ld-linux-aarch64.so.1"`; prefer `$PREFIX/glibc/bin/patchelf` via `glibc-runner`, fall back to a PATH `patchelf`; warn if the interpreter file is missing.
  11. Copy `/system/etc/resolv.conf` to `$PREFIX/glibc/etc/resolv.conf`; back up an existing target; warn (do not die) if the source is unreadable.
  12. Write the `glibc-runner` launcher wrapper with correctly escaped heredoc (N6).
  13. Disable auto-update by merging `env.DISABLE_AUTOUPDATER = "1"` into `~/.claude/settings.json` (never overwrite existing keys), with a timestamped backup.
  14. Run `claude --version` through the launcher; require the version string; `die` otherwise.
- Final block prints: Installation complete / version / Command: claude / Path.

### `uninstall-claude-v.sh`
- Same shebang, `set -eu`, banner, `[NN/NN]` style helper.
- Mirror **exactly** the paths the installer writes: `$BIN_PATH`, `$BIN_PATH.pre-patch`, `$BIN_PATH.bak.*`, `$LAUNCHER` (+ `.bak.*`), `$PREFIX/glibc/etc/resolv.conf` (+ `.bak.*`), `$CACHE_DIR`.
- Default: remove only what the installer created; **preserve** `~/.claude/settings.json` and `~/.claude/` user data.
- `FORCE=1` skips the confirmation prompt (default is non-interactive anyway — say so in the header).
- `REMOVE_USER_DATA=1` additionally removes `~/.claude/`.
- Never remove `$PREFIX` itself, never touch other binaries in `$PREFIX/bin`.
- End with a `command -v claude` check and a one-line verdict.

### `README.md` — exactly these sections, in order
1. `# Claude Code for Termux`
2. Intro: Android Termux only; installs from Anthropic's official release path; verifies against the signed manifest; then applies the Termux aarch64 compatibility patches. Name the compatibility failure only if it is in GROUND TRUTH or verified output; otherwise write "on affected Android kernels the runtime hits a seccomp-trapped syscall and exits".
3. `## Install` — one-shot (`pkg install -y git && git clone --depth=1 https://github.com/As-ok99/claude-v.git "$HOME/claude-v" && sh "$HOME/claude-v/install-claude-v.sh"`) then `sh ./install-claude-v.sh`. State that `curl ... | sh` is intentionally unsupported (N10).
4. `## Version status` — version, tag verified, platform artifact, status marker. From GROUND TRUTH or `TBD`.
5. `## What this installer does` — numbered 10–16 single-action steps matching the real execution order.
6. `## Requirements` — Android + Termux, `aarch64`/`arm64`, ~520 MB free, network to `downloads.claude.ai` and GitHub; then the packages the script installs via `pkg`.
7. `## Installer output` — one `text` block: banner + first and last `[NN/14]` lines, copied verbatim from what the script prints.
8. `## Installed files` — path bullets matching the real layout (binary, `.pre-patch`, launcher, glibc resolver, settings).
9. `## Verify installation` — 2–3 commands + expected-output `text` block.
10. `## Troubleshooting` — ≥2 failure modes, each with symptom, cause, fix, and what to include in a bug report.
11. `## Uninstall` — one-shot and local forms.
12. `## Remove user data` — `REMOVE_USER_DATA=1 sh ...` and what is preserved by default.
13. `## Auto-update policy` — the `json` snippet written to settings and one sentence on why auto-update is disabled for a patched install.
14. `## Patch details` — 2–3 sentences: what is downloaded, what is verified, what is patched, what is never rebuilt.
15. `## Disclaimer` — one sentence: not affiliated with or endorsed by Anthropic; Claude Code is published by Anthropic.
16. `## Open items` — only if a `TBD` remains.

Style: no emoji, no marketing adjectives, no badges, no images. Every command in a `sh` or `text` fenced block. `$HOME`-relative paths; never an absolute `/data/data/...` path in a command the reader is told to run.

### `.gitignore`
`.env`, `*.key`, `*.pem`, `id_*`, `.ssh/`, `*.bak.*`, `*.log`, `tmp/`

### `LICENSE`
Standard MIT text, `2026 As-ok99`.

## PHASE 3 — VERIFY (all must pass before any push)
```sh
sh -n install-claude-v.sh
sh -n uninstall-claude-v.sh
wc -l README.md install-claude-v.sh uninstall-claude-v.sh
grep -nE '$$\[|\blocal \b|pipefail' install-claude-v.sh uninstall-claude-v.sh
grep -c '2\.1\.220' install-claude-v.sh              # expect 1
grep -nE '&& [^|]*\|\| *true' install-claude-v.sh     # justify each hit (N2)
grep -n 'curl.*|.*sh' *.sh                            # expect nothing (N10)
grep -n '\.sha256' install-claude-v.sh                # expect nothing (N1)
grep -n 'Good signature' install-claude-v.sh          # expect 1 (N7)
grep -n 'pre-patch' install-claude-v.sh               # expect >=1 (N4)
grep -n 'GNUPGHOME' install-claude-v.sh               # expect >=1 (N13)
grep -nE 'ghp_|github_pat_|-----BEGIN|password=' -r . --exclude-dir=.git   # expect nothing
grep -n 'claude-v' README.md                          # every reference resolves
git status --porcelain                                # only the 5 files + AGENTS.md
```
Plus: every fenced `sh` block referencing a repo-local file → that file exists. Fix and re-run on any FAIL.

## PHASE 4 — CREATE AND PUSH (this exact order)
```sh
git init -b main
git add -A
git commit -m "feat: initial Claude Code for Termux installer"
gh repo create "As-ok99/claude-v" --public --description "Installs Claude Code from Anthropic's official release path on Android Termux aarch64, verifying the signed manifest and applying the required compatibility patches."
git remote add origin https://github.com/As-ok99/claude-v.git
git push -u origin main
gh repo edit "As-ok99/claude-v" --add-topic termux --add-topic android --add-topic claude-code --add-topic aarch64
```
- `gh repo create` comes **before** `git remote add`. If create fails because the repo exists → STOP.
- Never set an SSH remote. If push fails, print the exact error, run `git remote -v`, and STOP. Do not switch protocol, do not retry blindly.

## PHASE 5 — REPORT
Table: repo URL, default branch, commit SHA, each file with line count, visibility, `## Open items`. Then:
```sh
gh repo view "As-ok99/claude-v" --json url,visibility,defaultBranchRef,owner --jq .
```
Print the raw output as proof.

## STOP CONDITIONS
Stop and report — never improvise — if:
- `gh auth status` does not show `As-ok99` with a `repo` scope.
- The credential helper is missing.
- `user.name` or `user.email` is empty.
- `As-ok99/claude-v` already exists.
- A git repo already exists in the working tree.
- The working tree contains unexpected files.
- Any PHASE 3 check fails after one repair attempt.
- A step cannot be written without inventing a URL, JSON field, or package name.
- The spec would exceed the line caps — then drop step 2 (npm cleanup) and note it; never drop a verification step.
- Any command asks for interactive input or a password.
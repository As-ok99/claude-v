# Claude Code for Termux

Claude Code for Termux is an installer for Android Termux only, on `aarch64`
or `arm64`. It installs Claude Code from Anthropic's official release path,
verifies the download against the signed release manifest, then applies the
compatibility patches required to run it on Termux aarch64.

The compatibility problem is narrow. Anthropic ships a glibc-linked binary,
while native Termux binaries are linked against bionic, so the binary cannot
load as delivered. The installer points it at the Termux glibc runtime and
wraps it in a launcher; on affected Android kernels the runtime hits a
seccomp-trapped syscall and exits.

## Install

Primary form. No clone, no `git` needed: download the script to a file, read it
if you want, then run it.

```sh
curl -fsSL https://raw.githubusercontent.com/As-ok99/claude-v/main/install-claude-v.sh -o "$HOME/install-claude-v.sh"
sh "$HOME/install-claude-v.sh"
```

Alternative: clone the whole repository, which also gives you the README,
LICENSE, uninstaller and git history.

```sh
pkg install -y git && git clone --depth=1 https://github.com/As-ok99/claude-v.git "$HOME/claude-v" && sh "$HOME/claude-v/install-claude-v.sh"
```

Or run the script from an existing checkout:

```sh
sh ./install-claude-v.sh
```

`curl ... | sh` is intentionally not supported. Downloading the file first keeps
it readable before it runs; piping a remote response straight into a shell
removes that option.

## Version status

| Item | Value |
|---|---|
| Version | `2.1.220` |
| Tag | `v2.1.220`, confirmed against `repos/anthropics/claude-code` |
| Platform artifact | `linux-arm64/claude` |
| Artifact size | `271825824` bytes |
| Artifact SHA256 | `159e4a51d796f3bf14677577100f7efb845611b1ceaf0c30cbd8d4650d942185` |
| Status | verified against the signed manifest on 2026-12-02 |

The size and hash above are what the signed manifest publishes for this
version. The installer reads both from the manifest at run time and does not
hardcode them, so a version bump does not need a script change.

## What this installer does

1. Installs `curl`, `git`, `jq`, `gnupg`, `glibc-repo`, `glibc-runner`, `patchelf-glibc`.
2. Removes the deprecated `@anthropic-ai/claude-code` npm package if present.
3. Confirms tag `v2.1.220` through the GitHub API.
4. Clones `anthropics/claude-code` at that tag, shallow.
5. Checks that the upstream README still names the official release path, and stops if it does not.
6. Downloads the manifest, its detached signature and the signing key.
7. Imports the key into a throwaway keyring and pins fingerprint `31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE`.
8. Verifies the manifest signature and requires a `Good signature` line.
9. Reads the expected checksum and size for `linux-arm64` from the manifest.
10. Checks free space, then downloads the binary.
11. Compares the downloaded size and SHA256 against the manifest.
12. Installs the binary, keeps a `.pre-patch` copy, backs up any previous one.
13. Sets the glibc ELF interpreter and writes the glibc DNS configuration.
14. Writes the launcher, disables auto-update, then runs `claude --version`.

## Requirements

- Android with Termux. This is not a Linux distribution package.
- `aarch64` or `arm64`; the script warns on other architectures.
- About 520 MB free under `$HOME`: the binary plus its `.pre-patch` copy.
- Network access to `downloads.claude.ai` and `github.com`.
- No root. The script uses `pkg` and never `sudo`.

Packages the script installs with `pkg`: `curl`, `git`, `jq`, `gnupg`,
`glibc-repo`, `glibc-runner`, `patchelf-glibc`.

## Installer output

```text
Claude Code for Termux
Target version : 2.1.220
Platform       : linux-arm64
Install path   : /data/data/com.termux/files/home/.local/lib/claude-v/claude
Launcher       : /data/data/com.termux/files/usr/bin/claude

[01/14] Installing packages
        ok: curl, git, jq, gpg and sha256sum are available
...
[14/14] Checking the installed command
        ok: claude reports version 2.1.220

Installation complete
Version : 2.1.220
Command : claude
Path    : /data/data/com.termux/files/usr/bin/claude
```

## Installed files

- `$HOME/.local/lib/claude-v/claude` - the patched binary.
- `$HOME/.local/lib/claude-v/claude.pre-patch` - the verified artifact before patching.
- `$PREFIX/bin/claude` - the launcher, which runs the binary through `glibc-runner`.
- `$PREFIX/glibc/etc/resolv.conf` - DNS configuration copied from `/system/etc/resolv.conf`.
- `$PREFIX/glibc/etc/resolv.conf.termux-claude-v` - marker showing that copy came from this installer.
- `$HOME/.claude/settings.json` - settings with `DISABLE_AUTOUPDATER` merged in.
- `$HOME/.cache/claude-v` - clone and work directory, removed on exit.

Backups made by the installer use a `.bak.<timestamp>` suffix next to the file
they replace. If `/system/etc/resolv.conf` is not readable, as on many recent
Android releases, step 11 warns and leaves the existing glibc resolver
configuration untouched instead of failing the install.

## Verify installation

```sh
claude --version
ls -l "$HOME/.local/lib/claude-v"
sha256sum "$HOME/.local/lib/claude-v/claude.pre-patch"
```

```text
2.1.220 (Claude Code)
-rwxr-xr-x. 1 u0_a000 u0_a000 271956896 claude
-rwxr-xr-x. 1 u0_a000 u0_a000 271825824 claude.pre-patch
159e4a51d796f3bf14677577100f7efb845611b1ceaf0c30cbd8d4650d942185  /data/data/com.termux/files/home/.local/lib/claude-v/claude.pre-patch
```

The checksum belongs to `claude.pre-patch`, which is exactly the artifact the
manifest describes. The installed `claude` has a different hash and a slightly
larger size by design, because the interpreter was rewritten.

## Troubleshooting

### Size or checksum mismatch

- Symptom: `Size mismatch` or `Checksum mismatch`, with expected and actual values printed.
- Cause: a truncated download over a mobile connection, or a manifest that no longer matches the artifact.
- Fix: check `df -h "$HOME"` and re-run on a stable connection.
- Report: the full error line with both values, `uname -m`, and the target version.

### Signing key fingerprint mismatch

- Symptom: `Signing key fingerprint mismatch`, followed by two fingerprints.
- Cause: the downloaded key is not the pinned Anthropic key, or the key URL changed.
- Fix: stop and do not install. Re-check the key over a different network.
- Report: both fingerprints and the URL the script printed.

### claude --version fails at step 14

- Symptom: `claude --version failed`, `Exec format error`, or a silent kill.
- Cause: the interpreter patch did not apply, the glibc runtime is missing, or the kernel blocks a syscall.
- Fix: confirm `ls -l "$PREFIX/glibc/lib/ld-linux-aarch64.so.1"` exists, then re-run the installer.
- Report: the command output, `uname -m`, Android version and the output of `termux-info`.

## Uninstall

Without a checkout:

```sh
curl -fsSL https://raw.githubusercontent.com/As-ok99/claude-v/main/uninstall-claude-v.sh -o "$HOME/uninstall-claude-v.sh"
sh "$HOME/uninstall-claude-v.sh"
```

From a checkout:

```sh
sh ./uninstall-claude-v.sh
```

The uninstaller never prompts, so `FORCE=1` has no effect. It removes the
binary, the `.pre-patch` copy, the launcher, their backups and the cache
directory. The glibc resolver copy is removed only when this installer wrote it
and left its marker; a resolver file owned by a glibc package is left alone. It
never removes `$PREFIX` and never touches other binaries in `$PREFIX/bin`.

## Remove user data

```sh
REMOVE_USER_DATA=1 sh "$HOME/uninstall-claude-v.sh"
```

From a checkout:

```sh
REMOVE_USER_DATA=1 sh ./uninstall-claude-v.sh
```

By default `$HOME/.claude` is preserved, including `settings.json` and any
session data. Only the flag above deletes it.

## Auto-update policy

The installer merges this into `$HOME/.claude/settings.json`, keeping existing
keys:

```json
{
  "env": {
    "DISABLE_AUTOUPDATER": "1"
  }
}
```

Auto-update is disabled because a self-updated binary would replace the patched
artifact with an unpatched one that cannot start on Termux.

## Patch details

The installer downloads the `linux-arm64` binary from the official release path
and verifies it against the signed manifest before writing anything into place.
After verification it rewrites the ELF interpreter to the Termux glibc loader
and writes a `glibc-runner` launcher, keeping the verified file as
`claude.pre-patch`. Nothing is rebuilt from source and no upstream file is
modified.

## Credits

Credit for the original Termux approach goes to
[dextune/claude-code-termux](https://github.com/dextune/claude-code-termux),
which installs Claude Code on Termux aarch64 from the same signed release path
and documents the runtime compatibility work. This repository is a separate
implementation of that idea.

That URL was given to the LobeHub agent at
https://lobehub.com/agent/agt_TmlVfYBtRK9E, which wrote this repository's
`AGENTS.md`. The repository was then created on Termux with Opencode 2 running
DeepSeek V4.1 Flash Free.

## Disclaimer

This project is not affiliated with or endorsed by Anthropic; Claude Code is
published by Anthropic.

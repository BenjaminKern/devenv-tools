# Improvement Plan

## Status

Implemented (2026-12-27), pending the first run of the reworked workflow. The
implementation deviated from this plan in the places recorded under
"Implementation decisions" below; that section is the authoritative record of
what shipped.

## Goals

- Make the documented installation commands work reliably on macOS, Linux, and Windows.
- Prevent failed or unverified downloads from producing a partially working installation.
- Add fast, repeatable validation for pull requests.
- Reduce duplicated shell and installer logic without changing intended user behavior.
- Make builds and releases reproducible and recoverable.

## Guiding principles

1. Land small, independently reviewable changes.
2. Preserve existing command names and portable-install behavior unless a change is explicitly approved.
3. Test failure paths as well as successful installations.
4. Keep platform-specific code isolated from shared logic.
5. Do not delete or replace a working release until its replacement is ready.

## Priority 1: Documentation and installer interface

### Files

- `README.md`
- `get_devenv_tools.sh`

### Work

- Correct the POSIX installation example to include the required target argument, or implement host auto-detection and document that behavior.
- Document supported targets, prerequisites, installation directory requirements, and the shell/Neovim setup lines printed by the installer.
- Create the destination directory before canonicalizing its path.
- Use a portable way to resolve the absolute installation path.
- Validate unsupported targets and incompatible host/target combinations with clear errors.

### Acceptance criteria

- Every command in `README.md` matches the actual installer interface.
- Installing into a previously nonexistent directory works on supported platforms.
- Missing, invalid, and incompatible arguments produce actionable errors.

## Priority 2: Reliable and verified downloads

### Files

- `get_devenv_tools.sh`
- `get_devenv_tools.bat`
- `posix/build_git.sh`
- Download steps in `.github/workflows/ci.yml`

### Work

- Use curl options that fail on HTTP errors, show errors, follow redirects, and retry transient failures.
- Add checksum verification for downloaded archives and executables.
- Store a single source of truth for expected versions and checksums.
- Download to temporary files and move files into place only after verification succeeds.
- Clean up temporary files on success and failure.
- Ensure failed configuration downloads cannot be mistaken for successful installations.

### Acceptance criteria

- An HTTP 404, checksum mismatch, or interrupted download returns a nonzero status.
- A failed installation does not leave apparently valid configuration or executable files behind.
- Concurrent or repeated Windows installations do not collide over fixed temporary filenames.

## Priority 3: Fast CI validation

### Files

- `.github/workflows/ci.yml`

### Work

- Run lightweight checks on pull requests and pushes, independently of the expensive build matrix.
- Run ShellCheck on Bash scripts, `shfmt` in check mode, and Actionlint on the workflow.
- Make shell selection explicit in workflow steps and resolve the current quoting/escaping warnings.
- Apply a consistent shell formatting style.
- Keep the full platform build matrix separate from the fast lint job so failures are easy to diagnose.

### Acceptance criteria

- A pull request can run all fast checks without building LLVM or Neovim.
- The fast checks pass on the proposed changes.
- Workflow steps use the intended shell and correctly quoted paths.

## Priority 4: Shell helper correctness and initialization

### Files

- `devenv_tools.bash`
- `devenv_tools.zsh`

### Work

- Change `ffe` to forward arguments separately with `"$@"`, with explicit behavior for no arguments.
- Make `is_in_git_repo` detect repository context rather than requiring an existing `HEAD` commit.
- Rework the `gv` preview command to avoid interpolating filenames into shell code and parsing colored log output with `grep`.
- Preserve an existing Bash `PROMPT_COMMAND` instead of overwriting it.
- Use a stable, user-owned zsh completion cache instead of a PID-based file under `/tmp`.
- Quote installation paths used by `FZF_DEFAULT_COMMAND`, including paths containing spaces.
- Review whether setting `SHELL` and replacing `GIT_CONFIG_COUNT` are necessary; preserve existing user configuration where practical.
- Extract shared aliases and functions into a common file while retaining Bash- and Zsh-specific initialization.

### Acceptance criteria

- `ffe` handles patterns, paths, and multiple arguments as documented.
- Repository detection works in both new and existing repositories.
- Filenames containing spaces or shell metacharacters are handled safely.
- Sourcing either shell file does not discard existing prompt or Git configuration.
- Bash and Zsh behavior remains consistent for shared helpers.

## Priority 5: Reproducible builds and a shared tool manifest

### Files

- `.github/workflows/ci.yml`
- `get_devenv_tools.sh`
- `get_devenv_tools.bat`
- Potentially a new manifest such as `tools.lock` or `tools.json`

### Work

- Replace `@latest`, unpinned Cargo installs, mutable source branches, and mutable image tags with explicit versions, commits, or digests.
- Use locked dependency installation where supported.
- Define tool versions and download assets in one manifest consumed by CI and both installers.
- Package same-repository configuration files in the release archive instead of fetching them from `main` during installation.
- Cache or replace repeated LLVM and Neovim source builds with prebuilt artifacts where practical.

### Acceptance criteria

- Two builds from the same commit use the same tool versions and source revisions.
- CI and installers cannot silently select different versions.
- A release contains all files needed by its installers.
- Repeated builds benefit from caching or avoid unnecessary source compilation.

## Priority 6: Safe releases and Windows consistency

### Files

- `.github/workflows/ci.yml`
- `devenv_tools.bat`
- `get_devenv_tools.bat`

### Work

- Implement or remove the unused `force_release` input.
- Create and verify a new release before deleting or replacing the previous `latest` release.
- Make Visual Studio/`vswhere.exe` setup optional when it is not required for the portable tools.
- Quote Windows paths and check failures from Clink configuration commands.
- Align Windows macros with POSIX helpers where the behavior is intended to be identical.
- Add a release dry-run or validation step before changing the `latest` tag.

### Acceptance criteria

- A failed release creation leaves the previous `latest` release available.
- The release input has defined, tested behavior.
- Portable Windows setup works without a Visual Studio installation when Visual Studio is not required.
- Documented platform behavior is consistent across installers.

## Suggested implementation order

1. Correct documentation and installer path handling.
2. Add download error handling, checksums, and failure-path tests.
3. Add fast PR lint checks and resolve current workflow warnings.
4. Fix shell helper correctness and shared initialization.
5. Introduce the shared tool manifest and package complete releases.
6. Pin build inputs and improve build caching.
7. Harden release creation and finish Windows consistency work.

## Validation checklist

- [ ] `bash -n` passes for all Bash scripts.
- [ ] `zsh -n` passes for `devenv_tools.zsh`.
- [ ] ShellCheck passes for all applicable Bash scripts.
- [ ] `shfmt` reports no formatting differences after the formatting style is applied.
- [ ] Actionlint passes for `.github/workflows/ci.yml`.
- [ ] POSIX installation succeeds into a new directory for each supported target.
- [ ] Windows installation succeeds with a path containing spaces.
- [ ] Simulated HTTP and checksum failures are reported and do not leave partial installations.
- [ ] Shared Bash and Zsh helpers pass manual smoke tests.
- [ ] A failed release does not remove the existing `latest` release.

## Implementation decisions (what shipped, where it deviates)

1. **CI triggers: manual only.** The maintainer decided the workflow stays
   `workflow_dispatch`-only. The lint job runs inside the manual pipeline and
   gates the `all-jobs` summary; there are no push/pull_request triggers.
   A `concurrency` group serializes overlapping dispatches.
2. **Checksums: scoped down.** A per-asset checksum database was not built:
   the rolling `latest` assets are mutable by design, so pinning their
   checksums is impossible. Instead: `curl -f --retry` everywhere, downloads
   land in a private temp dir, and archives are verified (`tar tf`) before
   extraction. 404s and truncated downloads now abort with a nonzero status.
   Per-asset checksums for third-party downloads remain possible follow-up
   work where upstream publishes them.
3. **Single manifest:** `tools.env` (`KEY=VALUE`, parseable by bash, batch, and
   CI). It replaced the duplicated version blocks in both installers and all
   `@latest`/`--git`/branch clones in CI. The CI container image is pinned by
   digest (`CI_IMAGE_DIGEST`).
4. **Versioned releases deferred** (asset-storage cost of doubling every
   build). The `latest` release flow was hardened instead: nothing is deleted
   anymore; artifacts are verified before the tag moves, the release is
   updated in place (`allowUpdates`), and asset presence is verified after.
   A failed release leaves the previous assets available.
5. **LLVM prebuild split deferred;** ccache (Linux/macOS, cache keyed on
   LLVM version) landed instead. `ccache` is the only build tool not
   preinstalled in the `ci-images` container; it is installed via
   apt/sudo there. The unused `cmake-src` clone was removed.
6. **uv/ruff** now install from crates.io at pinned versions with `--locked`
   instead of `cargo install --git`.
7. **`gv` fix without `--preview-env`:** that fzf flag does not exist. A
   worktree cross-check then exposed that `{1}` is wrong for `git lg`:
   `--graph` glyphs shift the hash (and the index varies per line shape:
   `*`, `| *`, merge lines). The shipped fix uses the modern fzf field
   pattern: `--delimiter '^[*|/\\ ]+'` makes field 2 always the commit hash
   (fields are computed on ANSI-stripped text; verified with real fzf against
   linear, side-branch, merge, and connector lines in a linked worktree), the
   preview uses `"{2}"` behind an empty-line guard, and file filters are
   quoted with `printf %q`.
8. **`ffe` semantics:** arguments are forwarded as separate words to rg
   (`pattern [path...]`); with no arguments an empty pattern lists everything
   (previous behavior).
9. **bun zip extraction** uses `unzip -j` when available (GNU tar cannot read
   zip; the old `curl | tar` pipeline was suspect on Linux).
10. **Transitional self-healing:** installers verify that the release archive
    bundled `devenv_tools.*` and `gitconfig` and fetch only missing pieces
    from `main`, warning when they do. Once the first new release exists this
    is a no-op.
11. **Cross-repo dotfiles** are fetched at the pinned `DOTFILES_REV` commit
    instead of `main`.
12. **`force_release` removed** (it was never referenced).

## Validation checklist

- [x] `bash -n` passes for all Bash scripts (automated in the `lint` job).
- [x] `zsh -n` passes for `devenv_tools.zsh` (automated in the `lint` job).
- [x] ShellCheck passes for all applicable Bash scripts (automated).
- [x] `shfmt -i 2` reports no differences (automated; style: 2-space indent).
- [x] Actionlint passes for `.github/workflows/ci.yml` (automated; the
      pre-existing info-level warnings are resolved).
- [x] POSIX installation succeeds into a new directory (verified end-to-end
      on macOS/arm64; Linux path exercised by CI smoke checks).
- [ ] Windows installation succeeds with a path containing spaces (needs a
      Windows run; untested here).
- [x] Simulated HTTP failures are reported and abort (observed live: a 404 on
      a missing manifest file stopped the installer with a clear error).
- [x] Shared Bash and Zsh helpers pass manual smoke tests (GIT_CONFIG
      preservation, `ffe` arg forwarding, `gv` preview escaping, empty-repo
      detection, stable zcompdump).
- [ ] A failed release does not remove the existing `latest` release
      (implemented; verify on first CI run).

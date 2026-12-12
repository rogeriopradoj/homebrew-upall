# Upall

Update Oh My Zsh, Homebrew formulae and casks, Mac App Store apps, and Composer.
Upall uses the `brew` on your `PATH`, so the same script works with Apple Silicon
and Intel prefixes.

## Installation

```shell
brew tap rogeriopradoj/upall
brew install rogeriopradoj/upall/upall
```

## Usage

```shell
upall                                # All available updaters
upall --cask --low-disk --dry-run     # Show the stages without running Homebrew
upall --cask --low-disk --min-free-gib 12
upall --resume                       # Continue the unfinished workflow
upall --cask android-studio --low-disk --dry-run
upall --cask android-studio --low-disk
upall --cleanup                      # Standard Homebrew cleanup, with autoremove disabled
upall --help
```

Use `--formula`, `--cask`, `--mas`, `--composer`, or `--oh-my-zsh` to select one
updater. Pass a cask token or a full `owner/tap/token` after `--cask` to limit
the run to that cask. If Homebrew reports no upgrade for the selected cask,
Upall skips it. Homebrew metadata refreshes once before the selected formula or cask
upgrades. Casks use Homebrew's greedy mode, including casks marked as
auto-updating or `version :latest`. The legacy `brew cu` extension is no longer
required. Homebrew reports its own warnings about taps and discontinued casks.
An upgrade that Homebrew rejects is reported as a failure and the next item is
attempted. Review tap warnings before deciding which sources to trust.
When Homebrew marks an installed cask as disabled, Upall skips it if selected
explicitly or encountered in the upgrade list and reports Homebrew's reason.
Deprecated casks that are still enabled can be upgraded. If Upall cannot read
the metadata, it warns and lets Homebrew check upgrade eligibility as usual.

Set the free-space minimum with `--min-free-gib N` or `UPALL_MIN_FREE_GIB`
(default 5 GiB, 0 disables the check). Upall checks your home and temporary
filesystems, the Homebrew prefix and cache for Homebrew operations, and
`/Applications` when it exists. The minimum is a fixed floor. Large installers
may require additional room for extraction. In low-disk mode Upall removes
only the regular download file that Homebrew identifies for each successful
cask. Upall leaves unexpected paths and unsuccessful downloads in place.
Low-disk mode reports each removed download and totals the measured disk
usage for the current attempt. This measures the files before removal.
Actual free space can change by a different amount due to filesystem snapshots,
shared blocks, or other activity.
Run Upall after any other Homebrew installation or upgrade has finished.

Dry runs describe stages without running package managers or writing progress.
Add `--show-outdated` to inspect the cask queue using current Homebrew metadata:

```shell
upall --cask --low-disk --dry-run --show-outdated
upall --cask android-studio --dry-run --show-outdated
```

The preview disables Homebrew's automatic update and only queries cask
metadata. Homebrew may fetch metadata if its local cache needs it.
The final report lists
successful, failed, and skipped steps. Exit status 1 indicates a failed step or
an unmet space requirement. Exit status 2 indicates invalid options or an issue
with local progress state. Missing optional updaters are skipped in a full run
and reported as failures when explicitly selected.

Progress is stored in `${XDG_STATE_HOME:-$HOME/.local/state}/upall`, or in the
absolute path set by `UPALL_STATE_DIR`. Rerun with `upall --resume` to recover
the selector, cask, low-disk setting, and free-space minimum. Use
`upall --resume --dry-run` to see the saved workflow or add `--min-free-gib N`
to override its minimum for the current attempt. Progress created by versions
1.5 through 1.7 did not include a minimum. Those runs use the current
`UPALL_MIN_FREE_GIB` or the default unless you specify `--min-free-gib`.
If both update and cleanup runs are pending, `--resume` selects the update.
Use `--cleanup --resume` to select cleanup.

The updaters rediscover what is outdated and skip already recorded successes. A step
interrupted before it could record success can be attempted again. To start
over without discarding the old progress, choose another state directory. If
a forced shutdown leaves an empty `lock` directory behind, remove it with
`rmdir` only after confirming that Upall and the updater it started have stopped.

The Oh My Zsh step uses the `ZSH` installation directory if set, otherwise
`~/.oh-my-zsh`. Composer's global packages are updated even if that Composer
installation does not offer `self-update`.

## Review Homebrew trust and discontinued casks

List configured taps and explicit trust entries before deciding what to keep:

```shell
HOMEBREW_NO_AUTO_UPDATE=1 brew tap
HOMEBREW_NO_AUTO_UPDATE=1 brew trust
```

Running `brew trust` with no arguments lists entries without granting trust.
Review the exact formula, cask, or command named by a warning and verify its
source before trusting it. An installed item or a tapped repository alone
does not establish that you still need it. Upall does not use `brew cu`.
See [Homebrew's tap trust documentation](https://docs.brew.sh/Tap-Trust).

With `jq` available, list installed casks marked deprecated or disabled in
the metadata Homebrew can load:

```shell
(
  set -o pipefail
  HOMEBREW_NO_AUTO_UPDATE=1 brew info --cask --installed --json=v2 |
    jq -r '.casks[] | select(.deprecated or .disabled) |
      [(.full_token // .token),
       (if .disabled then "disabled" else "deprecated" end),
       (if .disabled then .disable_reason else .deprecation_reason end // "-"),
       (if .disabled then (.disable_replacement_cask // .disable_replacement_formula)
        else (.deprecation_replacement_cask // .deprecation_replacement_formula)
        end // "-")] | @tsv'
)
```

The columns are cask, status, reason, and suggested replacement, if any.
Review warnings alongside the result. Homebrew may omit entries it could
not load, so empty output does not rule out missing or untrusted metadata.
Compare against `HOMEBREW_NO_AUTO_UPDATE=1 brew list --cask` when needed.
A deprecated cask is scheduled for removal or disabling. A disabled cask
cannot be installed through its current definition. Check the reason and
review any replacement before deciding what to do with the installed app.

## Development

Run `bash tests/upall.sh` from the checkout with Bash, Zsh, and jq installed.
The suite uses temporary files and mock updaters. Run
`shellcheck bin/upall tests/upall.sh` to lint the shell scripts.
See [CHANGELOG.md](CHANGELOG.md) for version history.

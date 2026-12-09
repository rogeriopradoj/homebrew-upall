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
upall --cask --low-disk --resume      # Continue that workflow after interruption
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

Set the free-space minimum with `--min-free-gib N` or `UPALL_MIN_FREE_GIB`
(default 5 GiB, 0 disables the check). Upall checks your home and temporary
filesystems, the Homebrew prefix and cache for Homebrew operations, and
`/Applications` when it exists. The minimum is a fixed floor. Large installers
may require additional room for extraction. In low-disk mode Upall removes
only the regular download file that Homebrew identifies for each successful
cask. Upall leaves unexpected paths and unsuccessful downloads in place.
Run Upall after any other Homebrew installation or upgrade has finished.

Dry runs describe stages without listing actual pending packages, refreshing
metadata, running managers, or writing progress. The final report lists
successful, failed, and skipped steps. Exit status 1 indicates a failed step or
an unmet space requirement. Exit status 2 indicates invalid options or an issue
with local progress state. Missing optional updaters are skipped in a full run
and reported as failures when explicitly selected.

Progress is stored in `${XDG_STATE_HOME:-$HOME/.local/state}/upall`, or in the
absolute path set by `UPALL_STATE_DIR`. Rerun with `--resume` and the original
selector, cask token if specified, and low-disk setting. You can change the free-space minimum. The
updaters rediscover what is outdated and skip already recorded successes. A step
interrupted before it could record success can be attempted again. To start
over without discarding the old progress, choose another state directory. If
a forced shutdown leaves an empty `lock` directory behind, remove it with
`rmdir` only after confirming that Upall and the updater it started have stopped.

The Oh My Zsh step uses the `ZSH` installation directory if set, otherwise
`~/.oh-my-zsh`. Composer's global packages are updated even if that Composer
installation does not offer `self-update`.

## Development

Run `bash tests/upall.sh` from the checkout with Bash and Zsh installed.
The suite uses temporary files and mock updaters. Run
`shellcheck bin/upall tests/upall.sh` to lint the shell scripts.
See [CHANGELOG.md](CHANGELOG.md) for version history.

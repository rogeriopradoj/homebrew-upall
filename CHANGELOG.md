# Changelog

## 1.10.0

- Add `--show-outdated` to preview Homebrew's current cask queue during a dry
  run. Plain dry runs continue to avoid calling Homebrew.

## 1.9.0

- Report which cask downloads low-disk mode removes, their measured disk usage,
  and the total for the current attempt.

## 1.8.0

- Restore the saved selector, cask, low-disk setting, and minimum free space
  with `--resume`. Preview the saved workflow with `--resume --dry-run`.

## 1.7.0

- Skip casks marked disabled by Homebrew and report the reason in the summary.
  Deprecated casks that are still enabled and retryable upgrade failures keep
  their usual behavior.

## 1.6.0

- Pass a single cask token or `owner/tap/token` to `--cask`, including in
  low-disk mode. Dry runs show the selected cask, and resumed runs require the
  original selection.

## 1.5.0

- Update Homebrew formulae, greedy casks, and Mac App Store apps one item at a
  time. Use Homebrew directly for casks and drop the legacy `brew cu` extension.
- Add workflow selectors, a dry run without updater calls, a configurable
  free-space check, and a low-disk mode that discards each successful cask's
  verified cached download.
- Report successes, failures, and skipped operations. Resume from recorded
  successes after failures, interruption, or low disk space.
- Invoke the Oh My Zsh upgrader with Zsh and handle Composer installations
  without self-update support.
- Pin the Homebrew formula's download to an immutable script revision.

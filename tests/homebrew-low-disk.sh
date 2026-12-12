#!/usr/bin/env bash
set -euo pipefail
trap 'printf "::error file=tests/homebrew-low-disk.sh,line=%s::Fixture test failed\n" "$LINENO"' ERR

if [[ ${GITHUB_ACTIONS:-} != true || $(uname -s) != Darwin ]]; then
    printf '%s\n' 'Run this test on a disposable GitHub-hosted macOS runner.' >&2
    exit 2
fi

upall=$(cd "$(dirname "$0")/.." && pwd)/bin/upall
fixture=$(mktemp -d)
fixture=$(cd "$fixture" && pwd -P)
tap='upall-ci/fixture'
token='upall-ci-low-disk'
cask=$tap/$token
tap_source=$fixture/tap
mkdir -p "$tap_source/Casks"
git init --quiet --initial-branch=main "$tap_source"
git -C "$tap_source" config user.name 'Upall CI'
git -C "$tap_source" config user.email 'upall-ci@example.invalid'

export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
export UPALL_STATE_DIR="$fixture/state"

write_cask_version() {
    local version=$1 archive checksum
    printf '#!/bin/sh\necho "%s"\n' "$version" > "$fixture/$token"
    chmod +x "$fixture/$token"
    archive="$fixture/$token-$version.zip"
    zip -q -j "$archive" "$fixture/$token"
    checksum=$(shasum -a 256 "$archive" | awk '{print $1}')

    cat > "$tap_source/Casks/$token.rb" <<CASK
cask "$token" do
  version "$version"
  sha256 "$checksum"

  url "file://$archive"
  name "Upall CI fixture"
  desc "Prints the installed fixture version"
  homepage "https://github.com/rogeriopradoj/homebrew-upall"

  binary "$token"
end
CASK
    git -C "$tap_source" add "Casks/$token.rb"
    git -C "$tap_source" commit --quiet -m "Fixture $version"
}

write_cask_version 1.0
brew tap "$tap" "file://$tap_source"
brew install --cask "$cask"
binary=$(brew --prefix)/bin/$token
test "$("$binary")" = 1.0

write_cask_version 2.0
fixture_checkout=$(brew --repository "$tap")
git -C "$fixture_checkout" pull --ff-only
archive=$(brew --cache --cask "$cask")
test ! -e "$archive"
unrelated=$(mktemp "$(brew --cache)/downloads/upall-ci-unrelated.XXXXXX")

# Refresh only the local fixture tap. All cask and cache commands use real Homebrew.
UPALL_TEST_BREW=$(command -v brew)
export UPALL_TEST_BREW UPALL_TEST_TAP="$fixture_checkout"
mkdir "$fixture/bin"
cat > "$fixture/bin/brew" <<'WRAPPER'
#!/bin/sh
if [ "$#" -eq 1 ] && [ "$1" = update ]; then
    exec git -C "$UPALL_TEST_TAP" pull --ff-only
fi
exec "$UPALL_TEST_BREW" "$@"
WRAPPER
chmod +x "$fixture/bin/brew"
export PATH="$fixture/bin:$PATH"

"$upall" --cask "$cask" --dry-run --show-outdated | tee "$fixture/preview.log"
grep -Fx "  cask/$cask" "$fixture/preview.log"
test "$("$binary")" = 1.0
test ! -e "$archive"
test ! -e "$UPALL_STATE_DIR"

# Make the new archive unavailable for the first attempt without changing its checksum.
source_archive="$fixture/$token-2.0.zip"
mv "$source_archive" "$source_archive.offline"
failed_status=0
"$upall" --cask "$cask" --low-disk >"$fixture/failed.log" 2>&1 || failed_status=$?
# Keep the expected failure in the log without emitting GitHub error annotations.
annotation_token=$(uuidgen)
printf '::stop-commands::%s\n' "$annotation_token"
cat "$fixture/failed.log"
printf '::%s::\n' "$annotation_token"
test "$failed_status" -eq 1
grep -Fq 'Download failed on Cask' "$fixture/failed.log"
grep -Fxq "upall: Failed cask/$cask" "$fixture/failed.log"
test "$("$binary")" = 1.0
test -f "$UPALL_STATE_DIR/progress"
test ! -e "$archive"

mv "$source_archive.offline" "$source_archive"
"$upall" --resume | tee "$fixture/upall.log"
grep -Fx 'upall: Skipped brew/update (completed earlier)' "$fixture/upall.log"
grep -Fx "  cask/$cask" "$fixture/upall.log"
grep -F "upall: Removed cask/$cask cached download (" "$fixture/upall.log"
grep -Ex 'Cask cache removed this attempt: 1 download\(s\), [0-9]+ KiB measured, 0 unmeasured\.' "$fixture/upall.log"
test "$("$binary")" = 2.0
test ! -e "$archive"
test -f "$unrelated"
test ! -e "$UPALL_STATE_DIR/progress"
printf '%s\n' 'PASS Upall resumed the failed cask upgrade and removed only its cached download'

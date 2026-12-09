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
brew fetch --cask "$cask"
archive=$(brew --cache --cask "$cask")
test -f "$archive"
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
PATH="$fixture/bin:$PATH" "$upall" --cask "$cask" --low-disk | tee "$fixture/upall.log"
grep -Fx "  cask/$cask" "$fixture/upall.log"
grep -F "upall: Removed cask/$cask cached download (" "$fixture/upall.log"
grep -Ex 'Cask cache removed this attempt: 1 download\(s\), [0-9]+ KiB measured, 0 unmeasured\.' "$fixture/upall.log"
test "$("$binary")" = 2.0
test ! -e "$archive"
test -f "$unrelated"
printf '%s\n' 'PASS Homebrew upgraded the cask and Upall removed only its cached download'

#!/usr/bin/env bash
set -euo pipefail

upall=$(cd "$(dirname "$0")/.." && pwd)/bin/upall
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT
export HOME="$sandbox/home with spaces" ZSH="$sandbox/Oh My Zsh"
export UPALL_STATE_DIR="$sandbox/state" UPALL_MIN_FREE_GIB=5
export TEST_LOG="$sandbox/commands" TEST_CACHE="$sandbox/cache"
export TEST_PREFIX="$sandbox/prefix" TEST_MOCKS="$sandbox/mock"
export TEST_ARCHIVE
TEST_ARCHIVE="$TEST_CACHE/downloads/$(printf '%064d' 1)--large.pkg"
export PATH="$TEST_MOCKS:$PATH"
mkdir -p "$HOME" "$ZSH/tools" "$TEST_PREFIX" "$TEST_CACHE/downloads" "$TEST_MOCKS"
touch "$TEST_LOG" "$TEST_ARCHIVE" "$TEST_CACHE/keep"
cat > "$ZSH/tools/upgrade.sh" <<'MOCK'
local shell_name=zsh
[[ -n $ZSH_VERSION ]] || exit 80
printf 'omz %s %s\n' "$shell_name" "$ZSH" >> "$TEST_LOG"
MOCK
cat > "$TEST_MOCKS/brew" <<'MOCK'
#!/usr/bin/env bash
printf 'brew %s\n' "$*" >> "$TEST_LOG"
[[ $HOMEBREW_NO_AUTO_UPDATE == 1 && $HOMEBREW_NO_INSTALL_CLEANUP == 1 ]] || exit 81
case "$*" in
    '--prefix') echo "$TEST_PREFIX" ;;
    '--cache') echo "$TEST_CACHE" ;;
    '--cache --cask first'|'--cache --cask owner/tap/first') echo "${TEST_CACHE_OVERRIDE:-$TEST_ARCHIVE}" ;;
    '--cache --cask second') ;;
    'update') ;;
    'cleanup') [[ $HOMEBREW_NO_AUTOREMOVE == 1 ]] ;;
    'info --cask --installed --json=v2')
        if [[ ${TEST_CASK_METADATA_ERROR:-0} == 1 ]]; then exit 87; fi
        empty_inventory='{"casks":[]}'
        printf '%s\n' "${TEST_CASK_METADATA:-$empty_inventory}"
        ;;
    'outdated --formula --quiet') printf '%s\n' 'git' 'owner/tap/tool@2' ;;
    'outdated --cask --quiet --greedy')
        [[ ${TEST_DISCOVERY_FAILURE:-0} == 0 ]] || exit 82
        if [[ ${TEST_CASK_CURRENT:-0} == 1 ]]; then exit 0; fi
        printf '%s\n' first second
        ;;
    'outdated --cask --quiet --greedy first'|'outdated --cask --quiet --greedy owner/tap/first')
        if [[ ${TEST_CASK_CURRENT:-0} == 1 ]]; then exit 0; fi
        if [[ ${TEST_CASK_QUERY_ERROR:-0} == 1 ]]; then exit 1; fi
        printf '%s\n' first
        exit 1
        ;;
    'upgrade --formula git'|'upgrade --formula owner/tap/tool@2') ;;
    'upgrade --cask --greedy first'|'upgrade --cask --greedy owner/tap/first')
        if [[ ${TEST_INTERRUPT:-0} == 1 ]]; then kill -TERM "$PPID"; fi
        [[ ${TEST_FAIL_FIRST:-0} == 0 ]]
        ;;
    'upgrade --cask --greedy second')
        if [[ ${TEST_REQUIRE_REMOVAL:-0} == 1 && -e $TEST_ARCHIVE ]]; then exit 83; fi
        ;;
    *) exit 84 ;;
esac
MOCK
cat > "$TEST_MOCKS/df" <<'MOCK'
#!/usr/bin/env bash
available=100000000
if [[ ${TEST_DISK_LOW:-0} == 1 && $* == *"$TEST_CACHE" ]]; then available=100; fi
if [[ ${TEST_DROP_AFTER_FIRST:-0} == 1 && $* == *"$TEST_CACHE" ]] &&
    grep -Fqx 'brew upgrade --cask --greedy first' "$TEST_LOG"; then
    available=100
fi
printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\nmock 100000000 0 %s 0%% /\n' "$available"
MOCK
cat > "$TEST_MOCKS/du" <<'MOCK'
#!/usr/bin/env bash
[[ $1 == -k && $2 -ef $TEST_ARCHIVE ]] || exit 88
[[ ${TEST_DU_FAILURE:-0} == 0 ]] || exit 89
printf '2048\t%s\n' "$2"
MOCK
cat > "$TEST_MOCKS/mas" <<'MOCK'
#!/usr/bin/env bash
printf 'mas %s\n' "$*" >> "$TEST_LOG"
case "$*" in
    outdated) printf '  123 App Name (1 -> 2)\n456 Other App (2 -> 3)\n' ;;
    'upgrade 123'|'upgrade 456') ;;
    *) exit 85 ;;
esac
MOCK
cat > "$TEST_MOCKS/composer" <<'MOCK'
#!/usr/bin/env bash
printf 'composer %s\n' "$*" >> "$TEST_LOG"
case "$*" in
    'list --raw')
        if [[ ${TEST_COMPOSER_PACKAGED:-0} == 0 ]]; then echo 'self-update  description'; fi
        echo 'global  description'
        ;;
    'self-update'|'global update') ;;
    *) exit 86 ;;
esac
MOCK
chmod +x "$TEST_MOCKS/"*

fail() { printf 'FAIL %s\n' "$*" >&2; exit 1; }
expect_status() {
    local expected=$1 status=0
    shift
    "$upall" "$@" > "$sandbox/output" 2>&1 || status=$?
    if [[ $status != "$expected" ]]; then
        cat "$sandbox/output" >&2
        fail "expected exit $expected, got $status for $*"
    fi
}
logged() { grep -Fxq -- "$1" "$TEST_LOG" || fail "missing call $1"; }
not_logged() {
    if grep -Fxq -- "$1" "$TEST_LOG"; then fail "unexpected call $1"; fi
}
contains() { grep -Fq -- "$1" "$sandbox/output" || fail "missing output $1"; }
reset_log() { : > "$TEST_LOG"; }

expect_status 0 --version
contains 'upall version 1.10.0'
expect_status 0 --help
contains '--min-free-gib'
expect_status 0 --dry-run --low-disk
contains 'Upgrade outdated casks one at a time'
expect_status 0 --cask owner/tap/first --low-disk --dry-run
contains 'Upgrade owner/tap/first if outdated (greedy).'
[[ ! -s $TEST_LOG && ! -e $UPALL_STATE_DIR ]] || fail 'dry run changed state or called an updater'
expect_status 2 --min-free-gib 05
expect_status 2 --cask --formula
expect_status 2 --unknown
expect_status 2 --cask ../first
expect_status 2 --cask first second
expect_status 2 --cask ''
echo 'PASS CLI, validation and side-effect-free dry run'

expect_status 2 --show-outdated
expect_status 2 --formula --dry-run --show-outdated
[[ ! -s $TEST_LOG ]] || fail 'invalid preview ran Homebrew'
preview_metadata='{"casks":[{"token":"first","disabled":true,"disable_reason":"discontinued"}]}'
TEST_CASK_METADATA="$preview_metadata" expect_status 0 --cask --dry-run --show-outdated
contains 'Outdated casks (current Homebrew metadata)'
contains 'Skipped cask/first (disabled: discontinued)'
contains '  cask/second'
expected=$(printf '%s\n' 'brew outdated --cask --quiet --greedy' 'brew info --cask --installed --json=v2')
[[ $(cat "$TEST_LOG") == "$expected" && ! -e $UPALL_STATE_DIR ]] ||
    fail 'preview ran unexpected commands or wrote state'
reset_log
expect_status 0 --cask owner/tap/first --dry-run --show-outdated
contains '  cask/owner/tap/first'
not_logged 'brew outdated --cask --quiet --greedy'
not_logged 'brew upgrade --cask --greedy owner/tap/first'
reset_log
TEST_CASK_CURRENT=1 expect_status 0 --cask --dry-run --show-outdated
contains 'No outdated casks reported.'
TEST_DISCOVERY_FAILURE=1 expect_status 1 --cask --dry-run --show-outdated
contains 'Failed cask discovery'
[[ ! -e $UPALL_STATE_DIR ]] || fail 'preview created progress'
reset_log
echo 'PASS opt-in cask preview lists or skips entries without upgrading'

TEST_REQUIRE_REMOVAL=1 expect_status 0 --cask --low-disk
expected=$(printf '%s\n' 'brew --prefix' 'brew --cache' 'brew update' \
    'brew outdated --cask --quiet --greedy' 'brew info --cask --installed --json=v2' \
    'brew upgrade --cask --greedy first' \
    'brew --cache --cask first' 'brew upgrade --cask --greedy second' 'brew --cache --cask second')
[[ $(cat "$TEST_LOG") == "$expected" ]] || fail 'unexpected cask command order'
[[ ! -e $TEST_ARCHIVE && -e $TEST_CACHE/keep ]] || fail 'cleanup was not selective'
contains 'Succeeded (3)'
contains 'Removed cask/first cached download (2.00 MiB on disk).'
contains 'No cached download found for cask/second.'
contains 'Cask cache removed this attempt: 1 download(s), 2.00 MiB measured, 0 unmeasured.'
echo 'PASS sequential casks and selective cleanup'

reset_log
touch "$TEST_ARCHIVE"
TEST_DU_FAILURE=1 expect_status 0 --cask first --low-disk
contains 'Removed cask/first cached download (size unavailable).'
contains 'Cask cache removed this attempt: 1 download(s), 0 KiB measured, 1 unmeasured.'
[[ ! -e $TEST_ARCHIVE && -e $TEST_CACHE/keep ]] || fail 'measurement failure changed cleanup'
echo 'PASS cleanup still works when disk usage cannot be measured'

reset_log
disabled_metadata='{"casks":[{"token":"first","tap":"owner/tap","disabled":true,"disable_reason":"fails_gatekeeper_check"},{"token":"second","deprecated":true,"disabled":false}]}'
TEST_CASK_METADATA="$disabled_metadata" expect_status 0 --cask --low-disk
contains 'cask/first (disabled: fails_gatekeeper_check)'
contains 'Failed (0)'
not_logged 'brew upgrade --cask --greedy first'
not_logged 'brew --cache --cask first'
logged 'brew upgrade --cask --greedy second'
[[ ! -e $UPALL_STATE_DIR/progress ]] || fail 'disabled cask left resumable work'
reset_log
TEST_CASK_METADATA="$disabled_metadata" expect_status 0 --cask owner/tap/first --low-disk
contains 'cask/owner/tap/first (disabled: fails_gatekeeper_check)'
not_logged 'brew outdated --cask --quiet --greedy owner/tap/first'
not_logged 'brew upgrade --cask --greedy owner/tap/first'
echo 'PASS disabled casks are skipped in bulk and named workflows'

reset_log
TEST_CASK_METADATA_ERROR=1 TEST_FAIL_FIRST=1 expect_status 1 --cask
contains 'Could not inspect disabled casks'
contains 'Failed cask/first'
logged 'brew upgrade --cask --greedy second'
expect_status 0 --cask --resume
echo 'PASS missing metadata preserves retryable upgrade failures'

reset_log
touch "$TEST_ARCHIVE"
TEST_FAIL_FIRST=1 expect_status 1 --cask owner/tap/first --low-disk --min-free-gib 12
logged 'brew outdated --cask --quiet --greedy owner/tap/first'
logged 'brew upgrade --cask --greedy owner/tap/first'
not_logged 'brew outdated --cask --quiet --greedy'
not_logged 'brew upgrade --cask --greedy second'
not_logged 'brew --cache --cask owner/tap/first'
reset_log
expect_status 2 --cask first --low-disk --resume
expect_status 2 --cask --low-disk --resume
[[ ! -s $TEST_LOG ]] || fail 'resume with a different target called an updater'
saved_progress=$(cat "$UPALL_STATE_DIR/progress")
expect_status 0 --resume --dry-run
contains 'minimum free space: 12 GiB'
contains 'Upgrade owner/tap/first if outdated'
contains 'Discard the cached download'
[[ ! -s $TEST_LOG && ! -e $UPALL_STATE_DIR/lock ]] || fail 'resume dry run had side effects'
[[ $(cat "$UPALL_STATE_DIR/progress") == "$saved_progress" ]] || fail 'resume dry run changed progress'
expect_status 0 --resume --dry-run --min-free-gib 7
contains 'minimum free space: 7 GiB'
expect_status 0 --resume
logged 'brew upgrade --cask --greedy owner/tap/first'
logged 'brew --cache --cask owner/tap/first'
not_logged 'brew update'
not_logged 'brew upgrade --cask --greedy second'
[[ ! -e $TEST_ARCHIVE && -e $TEST_CACHE/keep ]] || fail 'selected cask cleanup was not selective'
echo 'PASS named cask isolation, cleanup and resume'

reset_log
TEST_CASK_CURRENT=1 expect_status 0 --cask first
contains 'cask/first (not reported as outdated)'
not_logged 'brew upgrade --cask --greedy first'
TEST_CASK_QUERY_ERROR=1 expect_status 1 --cask first
contains 'Failed cask/first discovery'
not_logged 'brew upgrade --cask --greedy first'
expect_status 0 --cask first --resume
logged 'brew upgrade --cask --greedy first'
echo 'PASS named cask outcomes and query failure recovery'

reset_log
printf '%s\n' '1.5.0 cask 0' 'done brew/update' 'done cask/first' > "$UPALL_STATE_DIR/progress"
expect_status 2 --cask first --resume
expect_status 0 --resume
not_logged 'brew update'
not_logged 'brew upgrade --cask --greedy first'
logged 'brew upgrade --cask --greedy second'
echo 'PASS progress compatibility with 1.5.0'

reset_log
printf '%s\n' '1.7.0 cleanup 0' > "$UPALL_STATE_DIR/cleanup-progress"
expect_status 0 --resume --dry-run
contains 'Run standard Homebrew cleanup'
[[ ! -s $TEST_LOG ]] || fail 'cleanup dry run ran Homebrew'
expect_status 0 --resume
logged 'brew cleanup'
[[ ! -e $UPALL_STATE_DIR/cleanup-progress ]] || fail 'cleanup resume left progress'
echo 'PASS cleanup-only progress is restored'

reset_log
printf '%s\n' '1.8.0 cask 1 first' 'min-free-gib 8' > "$UPALL_STATE_DIR/progress"
expect_status 0 --resume --dry-run
contains 'minimum free space: 8 GiB'
contains 'Upgrade first if outdated'
printf '%s\n' '1.10.0 cask 1 ../untrusted' 'min-free-gib 5' > "$UPALL_STATE_DIR/progress"
expect_status 2 --resume
contains 'Invalid saved cask'
[[ ! -s $TEST_LOG ]] || fail 'invalid progress ran Homebrew'
rm "$UPALL_STATE_DIR/progress"
echo 'PASS corrupt saved options fail before running Homebrew'

reset_log
touch "$TEST_ARCHIVE"
TEST_FAIL_FIRST=1 expect_status 1 --cask --low-disk
logged 'brew upgrade --cask --greedy second'
not_logged 'brew --cache --cask first'
[[ -f $TEST_ARCHIVE && -f $UPALL_STATE_DIR/progress ]] || fail 'failed install lost cache or progress'
contains 'Failed cask/first'
reset_log
expect_status 2 --resume --formula
expect_status 0 --resume --cask --low-disk
not_logged 'brew update'
not_logged 'brew upgrade --cask --greedy second'
logged 'brew upgrade --cask --greedy first'
contains 'completed earlier'
[[ ! -e $UPALL_STATE_DIR/progress ]] || fail 'completed resume left progress'
echo 'PASS failure isolation and resume'

reset_log
TEST_INTERRUPT=1 expect_status 143 --cask
contains 'Interrupted'
[[ -f $UPALL_STATE_DIR/progress && ! -e $UPALL_STATE_DIR/lock ]] ||
    fail 'interruption did not preserve progress and release lock'
not_logged 'brew upgrade --cask --greedy second'
reset_log
expect_status 0 --resume --cask
not_logged 'brew update'
logged 'brew upgrade --cask --greedy second'
echo 'PASS termination and resume'

reset_log
touch "$TEST_ARCHIVE"
TEST_DROP_AFTER_FIRST=1 expect_status 1 --cask
logged 'brew upgrade --cask --greedy first'
not_logged 'brew upgrade --cask --greedy second'
contains 'cask/second (disk space check)'
expect_status 0 --cleanup
logged 'brew cleanup'
[[ -f $UPALL_STATE_DIR/progress ]] || fail 'cleanup erased pending updates'
expect_status 0 --resume --cask
echo 'PASS free-space recheck and cleanup while an update is pending'

reset_log
TEST_DISK_LOW=1 expect_status 1 --cask
not_logged 'brew update'
TEST_DISK_LOW=1 expect_status 0 --cask --resume --min-free-gib 0
logged 'brew upgrade --cask --greedy second'
echo 'PASS cache volume check and threshold override on resume'

reset_log
TEST_CACHE_OVERRIDE="$TEST_CACHE/keep" expect_status 0 --cask --low-disk
contains 'unexpected download path'
[[ -e $TEST_CACHE/keep ]] || fail 'removed a file outside downloads'
rm "$TEST_ARCHIVE"
ln -s "$TEST_CACHE/keep" "$TEST_ARCHIVE"
expect_status 0 --cask --low-disk
contains 'unexpected download path'
[[ -L $TEST_ARCHIVE && -e $TEST_CACHE/keep ]] || fail 'removed symlink or target'
echo 'PASS unexpected cache paths and symlinks are preserved'

reset_log
TEST_DISCOVERY_FAILURE=1 expect_status 1 --cask
contains 'Failed cask discovery'
not_logged 'brew upgrade --cask --greedy first'
expect_status 0 --resume --cask
echo 'PASS discovery failure and recovery'

reset_log
expect_status 0
logged "omz zsh $ZSH"
logged 'brew upgrade --formula git'
logged 'brew upgrade --formula owner/tap/tool@2'
logged 'mas upgrade 123'
logged 'mas upgrade 456'
logged 'composer self-update'
logged 'composer global update'
not_logged 'brew cleanup'
expect_status 0 --mas
reset_log
TEST_COMPOSER_PACKAGED=1 expect_status 0 --composer
not_logged 'composer self-update'
logged 'composer global update'
echo 'PASS complete workflow and packaged Composer'

mkdir "$UPALL_STATE_DIR/lock"
reset_log
expect_status 2 --mas
[[ ! -s $TEST_LOG ]] || fail 'concurrent run called an updater'
echo 'PASS concurrent run lock'

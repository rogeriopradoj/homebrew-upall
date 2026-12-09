class Upall < Formula
  desc "Update macOS apps, packages, and developer tools"
  homepage "https://github.com/rogeriopradoj/homebrew-upall"
  url "https://raw.githubusercontent.com/rogeriopradoj/homebrew-upall/962896d735aee193d0f648f2b4a30a4e2fecd42a/bin/upall"
  version "1.8.0"
  sha256 "82f5be864e96156407c7ee7dbeaa69c7774b59a62ebaab21660603b7fea5b8be"

  depends_on :macos
  depends_on "jq"

  def install
    bin.install "upall"
  end

  test do
    assert_match "upall version #{version}", shell_output("#{bin}/upall --version")
    assert_match "Upgrade outdated casks one at a time",
                 shell_output("#{bin}/upall --cask --low-disk --dry-run")
    assert_match "Upgrade android-studio if outdated",
                 shell_output("#{bin}/upall --cask android-studio --low-disk --dry-run")
  end
end

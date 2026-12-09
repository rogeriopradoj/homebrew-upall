class Upall < Formula
  desc "Update macOS apps, packages, and developer tools"
  homepage "https://github.com/rogeriopradoj/homebrew-upall"
  url "https://raw.githubusercontent.com/rogeriopradoj/homebrew-upall/7ab7fbe98f72671b3b8ce7f67b1a6a71e73f645b/bin/upall"
  version "1.9.0"
  sha256 "a82d9dbbb6fc3777ecbde10f1d4504c86b07c10464421f7d0f67a1bbead77520"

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

class Upall < Formula
  desc "Update macOS apps, packages, and developer tools"
  homepage "https://github.com/rogeriopradoj/homebrew-upall"
  url "https://raw.githubusercontent.com/rogeriopradoj/homebrew-upall/8da1635a878744f5a7f794afab61fc3d0eae33b6/bin/upall"
  version "1.7.0"
  sha256 "199abd7f8bfbdc2b0dbea91b5dbb08332fc2511bed276272c6948be7ec68eebf"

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

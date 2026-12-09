class Upall < Formula
  desc "Update macOS apps, packages, and developer tools"
  homepage "https://github.com/rogeriopradoj/homebrew-upall"
  url "https://raw.githubusercontent.com/rogeriopradoj/homebrew-upall/bea24e6fc9d711a42af1b7fa132dbce671aadc52/bin/upall"
  version "1.6.0"
  sha256 "05d1464283d88dc92ec237c1a5cba01c7341363b3a3116c7b6cb86aa06d7cf9f"

  depends_on :macos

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

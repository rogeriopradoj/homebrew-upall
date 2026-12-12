class Upall < Formula
  desc "Update macOS apps, packages, and developer tools"
  homepage "https://github.com/rogeriopradoj/homebrew-upall"
  url "https://raw.githubusercontent.com/rogeriopradoj/homebrew-upall/6980a3f23d3f3d6aa7924fbeb43e8a077936a2e8/bin/upall"
  version "1.10.0"
  sha256 "70cdf983370551f3d595b1e07a6b3743a317c584b3cda0bead2f9eb4af31bccb"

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

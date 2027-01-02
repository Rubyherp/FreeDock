class Freedock < Formula
  desc "Multiple independent floating docks for macOS"
  homepage "https://github.com/Rubyherp/FreeDock"
  license "MIT"
  head "https://github.com/Rubyherp/FreeDock.git", branch: "main"

  depends_on :macos

  def install
    swift_version = Utils.safe_popen_read("swift", "--version")[/(?:Apple )?Swift version (\d+\.\d+)/, 1]
    if swift_version && Version.new(swift_version) < Version.new("6.0")
      odie "FreeDock requires Swift 6.0 or later (found #{swift_version}). " \
           "Update Xcode or Command Line Tools (`xcode-select --install`)."
    end

    system "./scripts/build.sh", "--release", "--host-arch", "--disable-sandbox",
           "--version", "1.0.0", "--build", "1"

    prefix.install "build/FreeDock.app"
    (bin/"freedock").write <<~SHELL
      #!/bin/bash
      exec open -a "#{opt_prefix}/FreeDock.app" "$@"
    SHELL
    chmod 0755, bin/"freedock"
  end

  def caveats
    <<~EOS
      FreeDock.app was installed to:
        #{opt_prefix}/FreeDock.app

      Launch it from Terminal with:
        freedock

      To add it to Applications (so Spotlight indexes it), copy the bundle:
        open -R "#{opt_prefix}/FreeDock.app"
      Copy the selected app into Applications and choose Replace on upgrades.
      Repeat after `brew upgrade --formula --fetch-HEAD rubyherp/freedock/freedock`.

      Local builds are ad-hoc signed, so rebuilding on upgrade may require
      re-granting Accessibility or Screen Recording access in System Settings.
    EOS
  end

  test do
    app = prefix/"FreeDock.app"
    assert_path_exists app/"Contents/MacOS/FreeDock"
    assert_path_exists app/"Contents/Info.plist"
    assert_path_exists app/"Contents/Resources/AppIcon.icns"
    assert_path_exists app/"Contents/Resources/SupportQR.png"
    assert_path_exists app/"Contents/Resources/LICENSE"
    assert_path_exists bin/"freedock"
    assert_predicate bin/"freedock", :executable?
    system "plutil", "-lint", app/"Contents/Info.plist"
    system "codesign", "--verify", "--deep", "--strict", app
  end
end

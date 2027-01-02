cask "freedock" do
  version "1.0.0"
  sha256 "00c8f4ffbb724c569b6830f2967413b6dd1010fdb86e9b575d75c6d1b4cae550"

  url "https://github.com/Rubyherp/FreeDock/releases/download/v#{version}/FreeDock-#{version}.dmg"
  name "FreeDock"
  desc "Multiple independent floating docks for macOS"
  homepage "https://github.com/Rubyherp/FreeDock"

  depends_on macos: ">= :monterey"

  app "FreeDock.app"

  uninstall quit: "com.freedock.app"

  caveats do
    <<~EOS
      FreeDock is ad-hoc signed and has not been notarized by Apple.
      If macOS blocks launch, review https://support.apple.com/en-us/102445
    EOS
  end
end

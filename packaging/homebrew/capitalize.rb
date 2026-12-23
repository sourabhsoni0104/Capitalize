# Homebrew cask for Capitalize.
#
# To publish: create a public repo named `homebrew-tap`, copy this file to
# `Casks/capitalize.rb` there, and set `version` + `sha256` for each release
# (the release workflow prints the checksum). Then anyone can run:
#
#   brew install --cask sourabhsoni0104/tap/capitalize
cask "capitalize" do
  version "1.0.0"
  sha256 :no_check # replace with the DMG's SHA-256 for each release

  url "https://github.com/sourabhsoni0104/Capitalize/releases/download/v#{version}/Capitalize-#{version}.dmg"
  name "Capitalize"
  desc "Change the case of selected text with the Caps Lock key"
  homepage "https://github.com/sourabhsoni0104/Capitalize"

  auto_updates true
  depends_on macos: ">= :ventura"

  app "Capitalize.app"

  uninstall quit: "com.sourabhsoni.Capitalize"

  zap trash: [
    "~/Library/Caches/com.sourabhsoni.Capitalize",
    "~/Library/HTTPStorages/com.sourabhsoni.Capitalize",
    "~/Library/Preferences/com.sourabhsoni.Capitalize.plist",
  ]
end

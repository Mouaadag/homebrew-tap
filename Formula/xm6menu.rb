class Xm6menu < Formula
  desc "Menu bar app to control Sony WH-1000XM6 headphones"
  homepage "https://github.com/Mouaadag/xm6menu"
  url "https://github.com/Mouaadag/xm6menu.git",
      tag:      "v1.0.0",
      revision: "356b0f560f8e603e662f2317bf5f43018ac5b41f"
  license "MIT"
  head "https://github.com/Mouaadag/xm6menu.git", branch: "main"

  depends_on "cmake" => :build
  depends_on xcode: ["27.0", :build]
  depends_on arch: :arm64
  depends_on macos: :golden_gate

  resource "fmt" do
    url "https://github.com/fmtlib/fmt.git",
        tag:      "12.1.0",
        revision: "407c905e45ad75fc29bf0f9bb7c5c2fd3475976f"
  end

  def install
    # The Sony library would download fmt while building: hand it over instead.
    (buildpath/"fmt").install resource("fmt")
    system "scripts/build-libmdr.sh", "-DFETCHCONTENT_SOURCE_DIR_FMT=#{buildpath}/fmt"

    # SwiftPM starts the C compiler itself, without the environment that
    # Homebrew's compiler wrapper relies on: give it the real compiler.
    ENV["CC"] = DevelopmentTools.locate("clang").to_s
    # Homebrew already builds in a sandbox, and SwiftPM cannot nest its own.
    ENV["XM6_SWIFT_FLAGS"] = "--disable-sandbox"
    # Built on the user's own Mac: an ad hoc signature is enough to run it.
    ENV["XM6_SIGN_IDENTITY"] = "-"
    system "scripts/bundle-app.sh", "XM6Menu", "XM6Menu"
    prefix.install "build/XM6Menu.app"

    (bin/"xm6menu").write <<~SH
      #!/bin/bash
      # Copies the XM6Menu.app built by Homebrew to /Applications (or to the
      # folder given as argument) and starts it.
      set -euo pipefail
      dest="${1:-/Applications}"
      app="$dest/XM6Menu.app"
      if [ ! -d "$dest" ] || [ ! -w "$dest" ]; then
          echo "error: cannot write to $dest" >&2
          exit 1
      fi
      running="^$app/Contents/MacOS/XM6Menu"
      if pgrep -f "$running" >/dev/null; then
          echo "Stopping the running XM6Menu"
          pkill -f "$running" || true
          for _ in 1 2 3 4 5 6 7 8 9 10; do
              pgrep -f "$running" >/dev/null || break
              sleep 0.5
          done
      fi
      rm -rf "$app"
      ditto "#{opt_prefix}/XM6Menu.app" "$app"
      echo "Installed $app"
      open "$app"
    SH
  end

  def caveats
    <<~EOS
      To copy XM6Menu.app to /Applications and start it, run:
        xm6menu
      Run it again after each upgrade. macOS then asks for Bluetooth access
      again, because the app is built on this Mac and has no stable signature.
    EOS
  end

  test do
    system "codesign", "--verify", "--strict", prefix/"XM6Menu.app"
  end
end

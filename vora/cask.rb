# Written by chrom-ar/packages (scripts/sign-release.sh). DO NOT EDIT.
cask "vora" do
  version "@VERSION@"

  on_macos do
    on_arm do
      sha256 "@vora_darwin_arm64.tar.gz@"
      url "https://github.com/chrom-ar/vora-cli/releases/download/v#{version}/vora_darwin_arm64.tar.gz"
    end
    on_intel do
      sha256 "@vora_darwin_amd64.tar.gz@"
      url "https://github.com/chrom-ar/vora-cli/releases/download/v#{version}/vora_darwin_amd64.tar.gz"
    end
  end
  on_linux do
    on_arm do
      sha256 "@vora_linux_arm64.tar.gz@"
      url "https://github.com/chrom-ar/vora-cli/releases/download/v#{version}/vora_linux_arm64.tar.gz"
    end
    on_intel do
      sha256 "@vora_linux_amd64.tar.gz@"
      url "https://github.com/chrom-ar/vora-cli/releases/download/v#{version}/vora_linux_amd64.tar.gz"
    end
  end

  name "vora"
  desc "Use Vora from the terminal: scans and findings"
  homepage "https://github.com/chrom-ar/vora-cli"

  livecheck do
    skip "Auto-generated on release."
  end

  binary "vora"

  postflight_steps do
    on_macos do
      run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{staged_path}}/vora"]
    end
  end

  zap :not_required
end

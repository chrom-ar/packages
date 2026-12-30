# Written by chrom-ar/packages (scripts/sign-release.sh). DO NOT EDIT.
cask "chroma" do
  version "@VERSION@"

  on_macos do
    on_arm do
      sha256 "@chroma_darwin_arm64.tar.gz@"
      url "https://github.com/chrom-ar/chroma-cli/releases/download/v#{version}/chroma_darwin_arm64.tar.gz"
    end
    on_intel do
      sha256 "@chroma_darwin_amd64.tar.gz@"
      url "https://github.com/chrom-ar/chroma-cli/releases/download/v#{version}/chroma_darwin_amd64.tar.gz"
    end
  end
  on_linux do
    on_arm do
      sha256 "@chroma_linux_arm64.tar.gz@"
      url "https://github.com/chrom-ar/chroma-cli/releases/download/v#{version}/chroma_linux_arm64.tar.gz"
    end
    on_intel do
      sha256 "@chroma_linux_amd64.tar.gz@"
      url "https://github.com/chrom-ar/chroma-cli/releases/download/v#{version}/chroma_linux_amd64.tar.gz"
    end
  end

  name "chroma"
  desc "Chroma from the terminal: Collector's issues, logs and source maps, HKr's findings and scans, and Abu's requests"
  homepage "https://github.com/chrom-ar/chroma-cli"

  livecheck do
    skip "Auto-generated on release."
  end

  binary "chroma"

  postflight_steps do
    on_macos do
      run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{staged_path}}/chroma"]
    end
  end

  zap :not_required
end

# yoshiki-m3-mba 固有の設定
#
# homebrew.brews / casks / taps は listOf 型のため、
# ここでの定義は ../homebrew.nix の共通定義に「追加」される (上書きではない)。
{pkgs, ...}: {
  # このマシンだけに入れる nix パッケージをここに書く
  environment.systemPackages = [
  ];

  homebrew = {
    brews = [
      # このマシンだけに入れる formula をここに書く
      # Database
      "mysql@8.4"
      # Database tools
      "tbls"
      # Other dev tools
      "stripe-cli"
    ];
    casks = [
      # このマシンだけに入れる cask をここに書く
      "gcloud-cli"
      # AI コーディングエージェント (CLI)
      "claude-code"
      # Claude Duet (Anthropic の AI エージェント デスクトップアプリ)
      "claude-duet"
      # Gemini デスクトップアプリ
      "google-gemini"
    ];
    taps = [
      # このマシンだけで使う tap をここに書く
    ];
  };
}

{
  pkgs,
  lib,
  inputs,
  ...
}: {
  homebrew = {
    enable = true;
    prefix = "/opt/homebrew";
    onActivation = {
      autoUpdate = true;
      cleanup = "uninstall";
    };
    # caskArgs = {
    #   appdir = "~/Applications";
    # };
    brews = [
      ### Languages & Runtimes
      # Python
      "uv"
      "python@3.14"
      "python@3.15"
      # Node.js
      "node@24"
      # "volta"
      # Lua
      "luarocks"
      # Java
      "openjdk@25"

      ### Development Tools
      # Editors & Terminals
      "neovim"
      # "vhs"
      "zellij"
      # Terminal utilities
      # "neofetch"
      "fastfetch"
      # "borders"
      "starship"
      "bat"
      "eza"
      "gawk"
      "fzf"
      "acxelerator/fzftask/fzftask"
      "curl"
      "colordiff"
      "dyff"
      "tokei"
      "direnv"
      "htop"
      "sheldon"
      "figlet"
      "act"
      "gum"
      "herdr"
      "httpie"
      "jc"
      "jq"
      "procs"
      "tree"
      "wget"
      # "ttyd"
      "ripgrep"
      # Git tools
      "lazygit"
      # "git-flow"
      "gh"
      "ghq"
      "worktrunk"
      # Docker tools
      # "lazydocker"
      "oxker"
      # "docker-completion"
      # Task runners
      "go-task"
      # Documentation & Writing
      "typst"
      # Other dev tools
      # "jmeter"
      # "ollama"
      "xcodegen"
      # "screenresolution"
      "sketchybar"
      # リポジトリの仕様とソースコードの整合性を検証する CLI
      "0xff-ai/tap/ael"

      ### Infrastructure & DevOps
      # AWS
      "aws-cdk"
      "awscli"
      "ecspresso"
      ### System & Security
      # Security tools
      "mas"
      "ykman"
      "mkcert"
      "nmap"
      # "sshpass"
      # System utilities
      "xdg-ninja"
      "im-select"
      "ios-deploy"
      # vm
      # "cirruslabs/cli/tart"

      ### Media Processing
      # Image processing
      "libsixel"
      "imagemagick"
      "gdk-pixbuf"
      "jpeg"
      "jpeg-xl"
      "libraw"
      "tesseract"
      "zimg"
      "jasper"
      "libultrahdr"
      "libmng"
      # Video processing
      "ffmpeg"
      "libbluray"
      "libvidstab"
      "rav1e"
      "srt"
      "theora"
      "xvid"
      "aribb24"
      "librist"
      # Audio processing
      "libsoxr"
      "opencore-amr"
      "rubberband"
      "speex"
      # Font & Text rendering
      "hunspell"
      # map
      "pmtiles"

      ### Core Libraries
      # Build tools & Compilers
      "cmake"
      # System libraries
      "shared-mime-info"
      "gdbm"
      "dbus"
      "libvterm"
      # Cryptography & Security libraries
      "libfido2"
      "mbedtls"
      # Networking libraries
      "libwebsockets"
      "rtmpdump"
      "unbound"
      # Compression libraries
      "zlib"
      "libzip"
      "snappy"
      # Data processing
      "hdf5"
      "c-blosc"
      "double-conversion"
      "msgpack"
      # Python dependencies
      "lapack"
      "openblas"
      "python-certifi"
      "python-cryptography"
      "rpds-py"

      ### Graphics & Display
      # Graphics libraries
      "frei0r"

      ### Other Libraries
      "liblqr"
      "libunibreak"
      "litehtml"
      "md4c"
      "assimp"
      "zeromq"
    ];
    taps = [
      {
        name = "0xff-ai/tap";
        trusted = true;
      }
      {
        name = "acxelerator/fzftask";
        trusted = true;
      }
      {
        name = "daipeihust/tap";
        trusted = true;
      }
      {
        name = "felixkratz/formulae";
        trusted = true;
      }
      {
        name = "hashicorp/tap";
        trusted = true;
      }
      {
        name = "jesseduffield/lazygit";
        trusted = true;
      }
      {
        name = "jesseduffield/lazydocker";
        trusted = true;
      }
      {
        name = "koekeishiya/formulae";
        trusted = true;
      }
      {
        name = "k1low/tap";
        trusted = true;
      }
      # "localstack/tap"
      {
        name = "nikitabobko/tap";
        trusted = true;
      }
      {
        name = "kayac/tap";
        trusted = true;
      }
    ];
    casks = [
      ### GUI Applications
      # AI
      "claude"
      "copilot-cli"
      "codex"
      # "google-gemini"
      # "antigravity"
      # "antigravity-ide"

      # terminal
      # "ghostty"
      "wezterm"
      # 永続セッション付きのターミナルマルチプレクサ (Rex.app)
      "rex-app"

      # browser
      "google-chrome"
      # ターミナル上で動くウェブブラウザ
      "terminal-browser"

      # note
      "obsidian"
      # "notion"
      # "figma"

      # window-manager
      "aerospace"
      # IDE
      "jetbrains-toolbox"
      "visual-studio-code"
      # Git
      "fork"
      # development
      # "aws-vault-binary"
      "docker-desktop"
      "session-manager-plugin"
      # Chat
      "slack"
      # Others
      "adobe-acrobat-reader"
      "insomnia"
      "minecraft"

      ### Fonts
      "font-cica"
      "font-hack-nerd-font"
      # icons for sketchybar
      "sf-symbols"
      # "font-google-sans-code"
      # "font-jetbrains-mono-nerd-font"
    ];
  };
}

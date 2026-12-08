#!/usr/bin/env bash
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LINKS_ONLY=false

for arg in "$@"; do
  case "$arg" in
    --links-only) LINKS_ONLY=true ;;
    -h|--help)
      cat <<'EOF'
用法: ./install.sh [选项]

选项:
  --links-only   仅建立配置文件软链接（跳过 Homebrew、运行时和插件安装）
  -h, --help     显示帮助信息
EOF
      exit 0
      ;;
    *)
      echo "未知参数: $arg (使用 --help 查看用法)" >&2
      exit 1
      ;;
  esac
done

BACKUP_DIR=""
backup_if_needed() {
  local target="$1"
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    if [ -z "$BACKUP_DIR" ]; then
      BACKUP_DIR="$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
      (umask 077 && mkdir -p "$BACKUP_DIR")
    fi
    local name
    name="$(basename "$target")"
    cp -p "$target" "$BACKUP_DIR/$name"
    rm -f "$target"
    echo "  备份原文件: $target -> $BACKUP_DIR/$name"
  fi
}

link_file() {
  local src="$1"
  local dst="$2"
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    echo "  已链接: $dst"
    return 0
  fi
  backup_if_needed "$dst"
  ln -snf "$src" "$dst"
  echo "  链接: $dst -> $src"
}

echo "==> [1/5] 建立配置文件软链接"
link_file "$DOTFILES/zsh/.zshrc"        "$HOME/.zshrc"
link_file "$DOTFILES/zsh/.zprofile"     "$HOME/.zprofile"
link_file "$DOTFILES/zsh/.bash_profile" "$HOME/.bash_profile"
link_file "$DOTFILES/git/.gitconfig"        "$HOME/.gitconfig"
link_file "$DOTFILES/git/.gitignore_global" "$HOME/.gitignore_global"
link_file "$DOTFILES/vscode/settings.json" \
          "$HOME/Library/Application Support/Code/User/settings.json"

# Docker daemon.json 采用“不存在时复制”，避免 Docker Desktop 覆盖时打断软链
if [ -f "$DOTFILES/docker/daemon.json" ] && [ ! -f "$HOME/.docker/daemon.json" ]; then
  mkdir -p "$HOME/.docker"
  cp "$DOTFILES/docker/daemon.json" "$HOME/.docker/daemon.json"
  echo "  已复制默认 Docker daemon.json -> ~/.docker/daemon.json"
fi

# 创建本机私密环境变量模板（仅在不存在时）
if [ ! -e "$HOME/.zshrc.local" ]; then
  (
    umask 077
    cat > "$HOME/.zshrc.local" <<'EOF'
# 本机私密环境变量（不提交到 git，权限 600）
# 换新机时从密码管理器填入真实值：
# export GITLAB_TOKEN=""
EOF
  )
  echo "  已创建私密环境变量模板: ~/.zshrc.local (权限 600)"
fi

if [ "$LINKS_ONLY" = true ]; then
  echo "✅ 软链接已完成（--links-only）。"
  exit 0
fi

echo "==> [2/5] 安装 Homebrew 与 Brewfile 软件清单"
if ! command -v brew >/dev/null 2>&1; then
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  else
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [ -x /opt/homebrew/bin/brew ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
  fi
fi

if ! brew bundle --file="$DOTFILES/Brewfile"; then
  echo "⚠️  brew bundle 有部分条目未安装成功（常见原因：软件已在 /Applications 手动安装），请稍后检查输出。"
fi

echo "==> [3/5] 配置 iTerm2 读取 dotfiles 目录"
if pgrep -xq iTerm2; then
  echo "  检测到 iTerm2 正在运行，跳过自动写入。请在 iTerm2 -> Settings -> General -> Settings 中勾选"
  echo "  'Load settings from a custom folder or URL' 并指向: $DOTFILES/iterm2"
else
  defaults write com.googlecode.iterm2 PrefsCustomFolder -string "$DOTFILES/iterm2"
  defaults write com.googlecode.iterm2 LoadPrefsFromCustomFolder -bool true
  echo "  已设置 iTerm2 配置目录 -> $DOTFILES/iterm2"
fi

echo "==> [4/5] 安装语言运行时（nvm / sdkman / uv Python）"
# nvm（设置 PROFILE=/dev/null 避免自动改写 ~/.zshrc）
if [ ! -d "$HOME/.nvm" ]; then
  PROFILE=/dev/null curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.41.0/install.sh | bash
fi
if [ -s "$HOME/.nvm/nvm.sh" ]; then
  set +u
  # shellcheck disable=SC1091
  source "$HOME/.nvm/nvm.sh"
  nvm ls 22 >/dev/null 2>&1 || nvm install 22
  nvm ls 24 >/dev/null 2>&1 || nvm install 24
  nvm alias default 22 >/dev/null
  set -u
fi

# sdkman（rcupdate=false 避免重复改写 shell rc）
if [ ! -d "$HOME/.sdkman" ]; then
  curl -fsSL "https://get.sdkman.io?rcupdate=false" | bash
fi
if [ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]; then
  set +u
  # shellcheck disable=SC1091
  source "$HOME/.sdkman/bin/sdkman-init.sh"
  [ -d "$HOME/.sdkman/candidates/java/current" ]  || sdk install java 21-tem || true
  [ -d "$HOME/.sdkman/candidates/maven/current" ] || sdk install maven 3.9.9 || true
  set -u
fi

# uv 托管的 Python 3.12
if command -v uv >/dev/null 2>&1; then
  if ! uv python list --only-installed 2>/dev/null | grep -q 'cpython-3\.12\.'; then
    uv python install 3.12 --default || true
  fi
fi

echo "==> [5/5] 安装 VS Code 插件"
CODE_BIN=""
if command -v code >/dev/null 2>&1; then
  CODE_BIN="$(command -v code)"
elif [ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]; then
  CODE_BIN="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
fi

if [ -n "$CODE_BIN" ] && [ -f "$DOTFILES/vscode/extensions.txt" ]; then
  INSTALLED_EXTS="$("$CODE_BIN" --list-extensions 2>/dev/null || true)"
  while IFS= read -r ext; do
    [ -z "$ext" ] && continue
    [[ "$ext" == \#* ]] && continue
    if printf '%s\n' "$INSTALLED_EXTS" | grep -iqx "$ext"; then
      echo "  已安装: $ext"
    else
      "$CODE_BIN" --install-extension "$ext" || echo "  ⚠️ 插件安装失败: $ext"
    fi
  done < "$DOTFILES/vscode/extensions.txt"
else
  echo "  未找到 VS Code CLI，跳过插件安装。"
fi

cat <<'EOF'

✅ 基础环境恢复完成！新开一个终端窗口即可生效。

👉 接下来请手动完成 4 件事（不存进 Git 的私密/手动项）：
   1) 生成新电脑独立 SSH Key 并上传公钥到 GitLab / GitHub：
      ssh-keygen -t ed25519 -C "mingrenchen@taosdata.com"
      pbcopy < ~/.ssh/id_ed25519.pub
   2) 从密码管理器补全 ~/.zshrc.local 里的 GITLAB_TOKEN 等密钥
   3) 按 README.md 安装非 Homebrew 软件（ToDesk、Apex CLI）并登录 Lark / 微信 / Docker / OpenVPN
   4) 如 iTerm2 尚未关联目录，在 Settings -> General -> Settings 勾选自定义目录 ~/dotfiles/iterm2
EOF

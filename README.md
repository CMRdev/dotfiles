# dotfiles

macOS 个人开发环境配置与一键恢复仓库。

> ⚠️ **安全约定**：请将本仓库设为 **Private（私有）**。任何密钥、Token、SSH 私钥都**不要**放进本仓库——统一放在本机 `~/.zshrc.local`（权限 `600`）或密码管理器里。

## 目录结构

```text
~/dotfiles/
├── Brewfile                 # Homebrew CLI 工具与 GUI 软件清单
├── install.sh               # 一键初始化 / 建立软链接脚本（幂等）
├── zsh/
│   ├── .zshrc               # nvm / sdkman / GITLAB_URL，末尾加载 ~/.zshrc.local
│   ├── .zprofile            # PATH、Homebrew、Docker CLI
│   └── .bash_profile        # bash 兼容配置
├── git/
│   ├── .gitconfig           # 全局 Git 配置
│   └── .gitignore_global    # 全局忽略文件（.DS_Store 等）
├── vscode/
│   ├── settings.json        # VS Code 用户配置
│   └── extensions.txt       # VS Code 插件清单
├── iterm2/
│   └── com.googlecode.iterm2.plist   # iTerm2 导出配置（XML 格式，方便 diff）
└── docker/
    └── daemon.json          # Docker Engine 配置（含镜像源与 GC 策略）
```

## 换新电脑恢复步骤（约 30 分钟）

1. **安装命令行工具并拉取仓库**
   ```bash
   xcode-select --install
   git clone <你的私有仓库地址> ~/dotfiles
   ```
2. **执行一键恢复**
   ```bash
   cd ~/dotfiles
   ./install.sh
   ```
   > 如果只需重建软链接（不装软件）：`./install.sh --links-only`
3. **补全私密项（绝不进 Git）**
   - 生成新电脑独立 SSH Key，并把公钥加到 GitLab（`https://git.tdengine.net`）/ GitHub：
     ```bash
     ssh-keygen -t ed25519 -C "mingrenchen@taosdata.com"
     pbcopy < ~/.ssh/id_ed25519.pub
     ```
   - 把 `GITLAB_TOKEN` 填入 `~/.zshrc.local`（脚本已自动创建，权限 `600`）。
4. **手动安装清单（不在 Homebrew 官方库里）**
   - **ToDesk**：官网下载 `.pkg` 安装
   - **Apex CLI**（`~/.apex`、`~/.local/bin/apex`）：按公司内部文档安装并配置 `~/.apex/config.yaml`
   - **OpenVPN Connect**：打开后重新导入 `.ovpn` 配置文件
   - **Meegle CLI**（飞书项目 CLI，npm 全局包，装在 nvm 的 Node 22 下）：`npm install -g @lark-project/meegle`；`~/.agents/skills/meegle` 为其 Agent 技能，本机配置在 `~/.meegle/`（不进 Git）
   - **Claude Code / ZCode / CC Switch**：登录后按需恢复账号与 API 配置
5. **新开一个终端窗口**，检查 `node -v`、`java -version`、`mvn -v`、`python3 --version`、`git config --global --list`。

## 日常维护

- **修改配置**：直接编辑 `~/.zshrc`、`~/.gitconfig`、VS Code 设置即可（都是软链接，会自动反映到 `~/dotfiles`）。
- **同步新增的 VS Code 插件**：
  ```bash
  "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" --list-extensions | sort \
    > ~/dotfiles/vscode/extensions.txt
  ```
- **同步新装的 Homebrew 软件**：以后装软件尽量用 `brew install` / `brew install --cask`，需要更新清单时编辑 `Brewfile` 或运行：
  ```bash
  brew bundle dump --force --file=~/dotfiles/Brewfile
  ```
  > ⚠️ `brew bundle dump` 只导出由 brew 管理的条目。本机多数软件是手动安装的（`brew bundle check` 会把它们列为待安装项），直接 dump 会把这些条目从清单里丢掉，这种情况请手动在 `Brewfile` 追加一行。
- **同步 Docker 配置变更**：若在 Docker Desktop 修改了 Engine 设置，可手动同步回仓库：
  ```bash
  cp ~/.docker/daemon.json ~/dotfiles/docker/daemon.json
  ```
- **提交推送**：
  ```bash
  cd ~/dotfiles
  git status && git diff
  git add -A && git commit -m "chore: update dotfiles" && git push
  ```

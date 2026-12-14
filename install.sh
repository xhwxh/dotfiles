#!/usr/bin/env bash
# 在一台 Mac 上应用这套配置。可以重复执行：已经完成的步骤会自动跳过。
# 只改你自己的 home 目录，不需要 sudo（安装 Homebrew 本身除外）。
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
DOT="$HOME/.dotfiles" # 所有软链接都经过这里，仓库挪了位置只要重新运行本脚本
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
ZSHRC_LINE='[[ -r "$HOME/.zshrc.shared" ]] && source "$HOME/.zshrc.shared"'

# 仓库里的文件 -> home 目录下的位置
LINKS=(
  "home/.zshrc.shared:.zshrc.shared"
  "home/.config/starship.toml:.config/starship.toml"
  "home/.config/nvim:.config/nvim"
  "home/.config/wezterm:.config/wezterm"
  "home/.config/herdr:.config/herdr"
  "home/AGENTS.md:.claude/CLAUDE.md"
  "home/AGENTS.md:.codex/AGENTS.md"
  "home/AGENTS.md:.config/opencode/AGENTS.md"
)

say()  { printf '\n==> %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
die()  { printf '\n错误：%s\n' "$*" >&2; exit 1; }

link_target() { # 软链接最终指向的绝对路径；目标不存在时，给出链接里写的原文
  realpath "$1" 2>/dev/null || readlink "$1"
}

backup() { # backup <home 下的相对路径>：挪到本次的备份目录，保留目录结构
  mkdir -p "$BACKUP_DIR/$(dirname "$1")"
  if [ -L "$HOME/$1" ]; then
    # 软链接挪走后可能指向别处（相对路径、经过 ~/.dotfiles 的路径），所以只记下它真正指向的位置
    link_target "$HOME/$1" > "$BACKUP_DIR/$1.symlink-target"
    rm "$HOME/$1"
    info "~/$1 原来是软链接，指向的位置记录在 $BACKUP_DIR/$1.symlink-target"
  else
    mv "$HOME/$1" "$BACKUP_DIR/$1"
    info "已备份 ~/$1 -> $BACKUP_DIR/$1"
  fi
}

[ "$(uname -s)" = "Darwin" ] || die "只支持 macOS。"
[ "$(id -u)" -ne 0 ] || die "不要用 sudo 运行本脚本。"
for entry in "${LINKS[@]}"; do
  [ -e "$DIR/${entry%%:*}" ] || die "仓库里没有 ${entry%%:*}，请检查 install.sh 里的 LINKS。"
done
if [ -e "$DOT" ] && [ ! -L "$DOT" ]; then
  die "~/.dotfiles 已存在且不是软链接，请先把它移走。"
fi

say "检查 Xcode 命令行工具（提供 git）"
if xcode-select -p >/dev/null 2>&1; then
  info "已安装"
else
  xcode-select --install || true
  die "已弹出 Xcode 命令行工具的安装窗口。装完后重新运行 ./install.sh。"
fi

say "检查 Homebrew"
BREW=""
for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  [ -x "$b" ] && { BREW="$b"; break; }
done
if [ -n "$BREW" ]; then
  info "已安装：$BREW"
else
  info "未找到 Homebrew，开始安装（需要管理员密码）"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [ -x "$b" ] && { BREW="$b"; break; }
  done
  [ -n "$BREW" ] || die "Homebrew 安装后仍然找不到 brew。"
fi
eval "$("$BREW" shellenv)"

say "安装 Brewfile 里的软件（已经装好的不升级）"
"$BREW" bundle install --no-upgrade --file="$DIR/Brewfile"

# 顺序很重要：先读出所有旧状态，再替换东西。
# 1. ~/.zshrc 最先处理：它可能链接到下面要替换的文件（比如 ~/.zshrc.shared），或者经过旧的 ~/.dotfiles 指向旧仓库。
# 2. 然后建配置文件的软链接。
# 3. 最后才切换 ~/.dotfiles，否则经过它的旧链接会指向新仓库。
say "检查 ~/.zshrc"
# ~/.zshrc 是本机文件，不进仓库。它的第一行加载 ~/.zshrc.shared，后面都是本机配置。
# 安装脚本往 ~/.zshrc 追加的内容也会留在本机，不会改到仓库。
if [ -L "$HOME/.zshrc" ]; then
  # 软链接通常是别的工具管理的。换成内容相同的普通文件，原来的配置继续生效，
  # 下面再按普通文件处理（备份内容、在开头加上加载 shared 的那一行）。
  target="$(link_target "$HOME/.zshrc")"
  mkdir -p "$BACKUP_DIR"
  printf '%s\n' "$target" > "$BACKUP_DIR/.zshrc.symlink-target"
  if [ -e "$HOME/.zshrc" ]; then
    cp "$HOME/.zshrc" "$HOME/.zshrc.install-tmp" # cp 读的是链接指向的内容
    mv -f "$HOME/.zshrc.install-tmp" "$HOME/.zshrc"
    info "~/.zshrc 原来是指向 $target 的软链接，已换成内容相同的普通文件"
  else
    rm "$HOME/.zshrc"
    info "~/.zshrc 原来是指向 $target 的软链接，但目标不存在，已删除"
  fi
  info "原来的链接目标记录在 $BACKUP_DIR/.zshrc.symlink-target"
fi
if [ ! -e "$HOME/.zshrc" ]; then
  printf '# ~/.zshrc：本机文件，不进 git\n%s\n\n# 以下是这台机器自己的配置\n' "$ZSHRC_LINE" > "$HOME/.zshrc"
  info "已创建 ~/.zshrc"
elif grep -qxF "$ZSHRC_LINE" "$HOME/.zshrc"; then # -x：整行匹配，注释掉的不算
  info "已经加载 ~/.zshrc.shared"
else
  mkdir -p "$BACKUP_DIR"
  cp -p "$HOME/.zshrc" "$BACKUP_DIR/.zshrc"
  info "已备份原来的 ~/.zshrc -> $BACKUP_DIR/.zshrc"
  {
    printf '# ~/.zshrc：本机文件，不进 git\n%s\n\n# 以下是这台机器自己的配置（原来 ~/.zshrc 的内容）\n' "$ZSHRC_LINE"
    cat "$BACKUP_DIR/.zshrc"
  } > "$HOME/.zshrc"
  info "已在 ~/.zshrc 开头加上加载 ~/.zshrc.shared 的一行"
  info "请检查 ~/.zshrc 里原来的内容：如果加载了 oh-my-zsh、powerlevel10k 等提示符或插件，"
  info "会和 ~/.zshrc.shared 里的设置冲突，删掉它们即可。"
fi

say "链接配置文件"
for entry in "${LINKS[@]}"; do
  src="$DOT/${entry%%:*}"
  rel="${entry##*:}"
  dest="$HOME/$rel"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    info "~/$rel 已链接"
    continue
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    backup "$rel"
  fi
  mkdir -p "$(dirname "$dest")"
  ln -s "$src" "$dest"
  info "~/$rel -> $src"
done

say "链接仓库到 ~/.dotfiles"
if [ ! -L "$DOT" ]; then
  ln -s "$DIR" "$DOT"
  info "已创建 ~/.dotfiles -> $DIR"
elif [ "$(cd "$DOT" 2>/dev/null && pwd -P)" = "$DIR" ]; then
  info "已指向 $DIR"
else
  info "原来指向 $(link_target "$DOT")"
  ln -sfn "$DIR" "$DOT"
  info "已改为指向 $DIR"
fi

say "让 iTerm2 从仓库读取设置"
# iTerm2 的全部设置（包括 profile）保存在 iterm2/ 里。保存方式是手动：在 iTerm2 里
# Settings > General > Settings 点 Save Now 才会写回仓库。手动是 iTerm2 的默认值，不用额外设置。
ITERM_DOMAIN=com.googlecode.iterm2
ITERM_DIR="$DOT/iterm2"
current="$(defaults read "$ITERM_DOMAIN" PrefsCustomFolder 2>/dev/null || true)"
enabled="$(defaults read "$ITERM_DOMAIN" LoadPrefsFromCustomFolder 2>/dev/null || true)"
if [ "$enabled" = "1" ] && [ -n "$current" ] \
  && [ "$(realpath "$current" 2>/dev/null)" = "$(realpath "$ITERM_DIR")" ]; then
  info "已设置：$current"
elif [[ "$(ps -axo comm)" == *"iTerm.app/Contents/MacOS/iTerm2"* ]]; then
  # iTerm2 运行时会用内存里的设置覆盖这里写入的值，所以只在它关闭时写
  info "iTerm2 正在运行，跳过。退出 iTerm2 后，在 Terminal.app 里重新运行 ./install.sh。"
else
  defaults write "$ITERM_DOMAIN" PrefsCustomFolder -string "$ITERM_DIR"
  defaults write "$ITERM_DOMAIN" LoadPrefsFromCustomFolder -bool true
  info "已设置为 ${ITERM_DIR}，下次打开 iTerm2 生效"
fi

say "检查仓库状态"
if [ -n "$(git -C "$DIR" status --porcelain)" ]; then
  info "仓库里有未提交的修改。如果不是你自己改的，可能是某个程序改到了链接过去的配置文件："
  git -C "$DIR" status --short | sed 's/^/      /'
else
  info "干净"
fi

say "完成。新开一个终端窗口即可使用新配置。"
if [ -d "$BACKUP_DIR" ]; then
  info "被替换的文件备份在：$BACKUP_DIR"
fi

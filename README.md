# dotfiles

我的 macOS 配置：一个 Brewfile 加上一批配置文件，`./install.sh` 一条命令应用到一台 Mac 上。
不用 Nix，只动自己的 home 目录，不需要 sudo（安装 Homebrew 本身除外）。

nvim、wezterm、herdr 的配置和 `home/AGENTS.md` 来自 [kunchenguid/dotfiles](https://github.com/kunchenguid/dotfiles)（MIT-0 许可）。这是一个独立的仓库，不是 fork。

## 整体架构

```
Brewfile                   要用 Homebrew 安装的软件
install.sh                 应用配置：装软件、建软链接、写入全局 agent 规则、保证 ~/.zshrc 第一行加载 shared。可以重复执行
home/                      真实的配置文件，软链接到 ~ 下，改完立即生效
  .zshrc.shared              跨机器通用的 zsh 配置
  .config/starship.toml      提示符
  .config/nvim/              Neovim
  .config/wezterm/           WezTerm 终端
  .config/herdr/             herdr（终端多路复用器）
  AGENTS.md                  全局 AI agent 规则
  CLAUDE.md                  在 home/ 目录里工作的 Claude 用，内容只有 @AGENTS.md
iterm2/                    iTerm2 的全部设置，iTerm2 直接从这里读取（不是软链接）
AGENTS.md                  给在本仓库里工作的 AI agent 看的说明
CLAUDE.md                  内容只有 @AGENTS.md，让 Claude Code 读同一份说明
```

装好之后，home 目录下的文件分别是这样来的：

| 路径 | 来源 | 进不进 git |
|---|---|---|
| `~/.dotfiles` | 指向本仓库的软链接 | - |
| `~/.zshrc.shared` | 软链接 → `~/.dotfiles/home/.zshrc.shared` | 进 |
| `~/.config/starship.toml`、`nvim`、`wezterm`、`herdr` | 软链接 → `~/.dotfiles/home/.config/...` | 进 |
| `~/.claude/CLAUDE.md`、`~/.codex/AGENTS.md`、`~/.config/opencode/AGENTS.md` | **本机普通文件**，`home/AGENTS.md` 的内容作为一段带标记的内容写在里面，详见[AGENTS.md 和 CLAUDE.md](#agentsmd-和-claudemd) | 文件不进，那一段的来源进 |
| `~/.zshrc` | **每台机器自己的普通文件** | **不进** |
| iTerm2 设置 | iTerm2 从 `~/.dotfiles/iterm2/` 读取，详见[iTerm2](#iterm2) | 进 |

因为是软链接，改 `~/.config/nvim/...` 就是在改仓库里的文件，`git diff` 能直接看到。agent 规则文件除外，见下面。

### AGENTS.md 和 CLAUDE.md

Codex 和 opencode 读的是 `AGENTS.md`，Claude Code 读的是 `CLAUDE.md`。

- **全局规则**：只维护 `home/AGENTS.md` 一份。`install.sh` 把它的内容写进 `~/.claude/CLAUDE.md`、`~/.codex/AGENTS.md`、`~/.config/opencode/AGENTS.md`，三个工具读到的内容一样。
- **仓库级说明**：`CLAUDE.md` 的内容只有一行 `@AGENTS.md`，意思是"导入同目录的 AGENTS.md"。所以也只需要维护 `AGENTS.md`。

**为什么全局规则不用软链接**：别的程序（比如公司电脑上的脚本）也会往这三个文件里写自己的规则，有的程序遇到软链接就直接失败。所以这三个文件都是本机普通文件，仓库的内容是其中带标记的一段：

```markdown
（别的程序写的内容，install.sh 不碰）

<!-- BEGIN dotfiles home/AGENTS.md: managed by ~/.dotfiles/install.sh, edit the repo instead -->
（home/AGENTS.md 的内容）
<!-- END dotfiles home/AGENTS.md -->
```

`install.sh` 对三个文件分别处理，每次要改文件前都会说明要做什么，输入 `y` 才执行，否则跳过这个文件：

| 文件状态 | 处理 |
|---|---|
| 不存在 | 新建，写入这一段 |
| 存在，没有标记 | 先备份，把这一段加到文件末尾 |
| 有标记，内容和仓库一样 | 不动，也不问 |
| 有标记，内容和仓库不一样 | 先备份，覆盖标记之间的内容，位置不变 |
| 软链接、目录，或者标记不完整 | 报错，不处理这个文件。其他文件照常处理，脚本最后以失败退出 |

不是在终端里交互运行时没法确认，所有要改的文件都会跳过。

因此：
- 改了 `home/AGENTS.md` 要重新运行 `./install.sh` 才生效。
- 直接改本机文件里标记之间的内容，下次运行会被覆盖（覆盖前会问，也会备份）。想长期保留的规则改仓库，只给这台电脑的写在标记外面。
- 以前的 `install.sh` 把这三个位置建成了软链接，现在会报错。`rm` 掉这些软链接再运行即可。

## zsh 配置

只有两个文件：

```zsh
# ~/.zshrc：本机文件，不进 git
[[ -r "$HOME/.zshrc.shared" ]] && source "$HOME/.zshrc.shared"

# 以下是这台机器自己的配置
...
```

| 文件 | 放什么 |
|---|---|
| `~/.zshrc.shared`（仓库里） | Homebrew 环境、历史记录、补全、插件（自动建议和语法高亮）、fzf 快捷键、starship、通用 alias 和函数、可移植的 PATH |
| `~/.zshrc`（本机） | 本机绝对路径、公司内部配置、token、拿不准是否通用的东西，以及**安装脚本自动追加的内容** |

`~/.zshrc` 里的内容在 shared 之后执行，所以可以覆盖 shared 里的设置。

**为什么 `~/.zshrc` 不放进仓库**：很多安装脚本（nvm、conda、各种公司内部工具）会自动往 `~/.zshrc` 末尾追加内容。`~/.zshrc` 是本机普通文件，这些内容就自然留在本机，不会改到仓库。在一台不能 commit 的电脑上，仓库也始终是干净的。

PATH 用 zsh 数组的写法。shared 里已经执行了 `typeset -U path`，重复的条目会自动去掉：

```zsh
path=("$HOME/some/bin" $path)  # 加到最前面
path+=("$HOME/other/bin")      # 加到最后面
export PATH
```

一个小限制：语法高亮插件要求最后加载，所以它在 shared 的末尾。`~/.zshrc` 里如果定义了新的快捷键 widget，高亮可能不认识它。一般的 PATH、环境变量、alias 不受影响。

## 在新 Mac 上初始化

```sh
mkdir -p ~/github/xhwxh && cd ~/github/xhwxh
git clone https://github.com/xhwxh/dotfiles.git dotfiles
cd dotfiles
./install.sh
```

`install.sh` 依次做这些事，每一步都会先检查，已经完成就跳过：

1. 检查仓库里 `LINKS` 列出的文件都存在，`~/.dotfiles` 不是一个真实目录。不满足就直接退出，什么都不改。
2. 检查 Xcode 命令行工具，没有就弹出安装窗口。
3. 检查 Homebrew，没有就安装（这一步需要管理员密码）。
4. `brew bundle install --no-upgrade`：只补装缺的软件，已经装好的不升级。
5. 处理 `~/.zshrc`：
   - 是软链接（别的工具管理的）：换成内容相同的普通文件，再按下面的规则处理
   - 不存在：新建，第一行加载 shared
   - 存在但没有那一行：先备份，再把那一行加到开头，原来的内容保留在下面作为本机配置
   - 已经有那一行：不动。判断时要求整行完全相同，所以不要改这一行，也不要在它后面加注释
6. 建软链接。目标位置原来有东西的话，先备份到 `~/.dotfiles-backup/<时间>/`。
   写入全局 agent 规则，见[AGENTS.md 和 CLAUDE.md](#agentsmd-和-claudemd)，需要逐个确认。
7. 把仓库软链接到 `~/.dotfiles`。
8. 让 iTerm2 从 `~/.dotfiles/iterm2/` 读取设置。iTerm2 正在运行时会跳过，见[iTerm2](#iterm2)。
9. 检查仓库有没有未提交的修改。如果不是你自己改的，说明有程序改到了链接过去的配置文件。

第 5 到 7 步的顺序是有意的：先读出所有旧状态，再替换东西。`~/.zshrc` 可能链接到第 6 步要替换的文件（比如 `~/.zshrc.shared`），原来的软链接也可能经过旧的 `~/.dotfiles` 指向旧仓库，顺序反了就读不到旧内容。

完成后新开一个终端窗口。

如果第 5 步保留下来的原内容里有加载 oh-my-zsh、powerlevel10k 之类的代码，会和 shared 冲突，要手动删掉。

## 哪些修改要重新运行 install.sh

| 改了什么 | 要做什么 |
|---|---|
| `home/.zshrc.shared` 或 `~/.zshrc` | 新开终端，或者 `source ~/.zshrc` |
| `home/.config/starship.toml` | 下一个提示符就生效 |
| `home/.config/nvim` | 重启 nvim |
| `home/.config/wezterm` | WezTerm 保存后自动重新加载 |
| `home/.config/herdr` | 重启 herdr |
| `home/AGENTS.md` | `./install.sh`，再新开 agent 会话 |
| `iterm2/`（pull 下来的新设置） | 重启 iTerm2 |
| `Brewfile` 里加了软件 | `./install.sh`，或者直接 `brew install` |
| 在 `install.sh` 的 `LINKS` 里新增了一个链接 | `./install.sh` |
| 仓库挪了位置 | `./install.sh`，会重新指向 `~/.dotfiles` |

## iTerm2

iTerm2 的全部设置（全局设置和所有 profile）存在 `iterm2/com.googlecode.iterm2.plist`。
`install.sh` 让 iTerm2 启动时从这个目录读取，对应 Settings > General > Settings 里的
「Load settings from a custom folder or URL」。

**保存方式是手动的。** 在 Settings 里改的东西立即生效，但只存在本机。要进仓库，得在
Settings > General > Settings 点 **Save Now**，再 commit。没保存就重启 iTerm2，改动会丢。
选手动而不是自动保存，是为了不让挪窗口这类小事也改到仓库。

**`install.sh` 要在 iTerm2 关闭时运行这一步。** iTerm2 运行时会用内存里的设置覆盖写入的值，
所以如果检测到 iTerm2 在运行，脚本会跳过这一步。退出 iTerm2，在 Terminal.app 里重新运行
`./install.sh` 即可。

**已经在用 iTerm2 的机器，先保存本机独有的 profile。** 开启后，本机的设置会被仓库里的替换掉。
如果有仓库里没有的 profile，先在 Settings > Profiles 选中它，Other Actions > Save Profile as JSON
导出；开启后用 Other Actions > Import JSON Profiles 导入，再 Save Now、commit。

窗口位置、设备标识（`NoSync` 开头的 key）等本机信息，iTerm2 保存时会自动排除，不会进仓库。

## 添加和删除命令行工具

**添加**：在 `Brewfile` 里加一行（`brew "名字"` 或 `cask "名字"`），然后 `./install.sh`。
也可以先 `brew install 名字` 试用，确定要留下再写进 Brewfile。

**删除**：从 `Brewfile` 删掉那一行，再 `brew uninstall 名字`。
从 Brewfile 删掉不会自动卸载，`install.sh` 也永远不会卸载任何东西。

查看哪些装了但不在 Brewfile 里：

```sh
brew bundle cleanup --file="$HOME/.dotfiles/Brewfile"   # 只列出来，不加 --force 不会真的卸载
```

## 管理新的配置文件

比如想让 `~/.config/lazygit` 也进仓库：

1. `mv ~/.config/lazygit ~/.dotfiles/home/.config/lazygit`
2. 在 `install.sh` 的 `LINKS` 里加一行 `"home/.config/lazygit:.config/lazygit"`
3. `./install.sh`

**只放你自己会改的配置。** 安装脚本或程序本身会自动修改的文件（`~/.zshrc`、`~/.zprofile`、`~/.gitconfig` 等），留成本机文件。

## 更新软件

```sh
brew update && brew upgrade
```

Brewfile 不锁定版本，装的总是最新版。

升级 iTerm2 会让 iTerm2 退出，所以 `brew upgrade --cask iterm2` 要在 Terminal.app 或别的终端里跑。

## 在多台 Mac 之间同步

**个人电脑（可以 commit）：**

```sh
cd ~/.dotfiles
git add -A && git commit -m "..." && git push
```

**其他电脑（包括公司电脑），只拉取：**

```sh
cd ~/.dotfiles && git pull
```

shared、nvim 这类软链接的配置 pull 下来就生效，iTerm2 的设置要重启 iTerm2 才生效。Brewfile 有变化时再跑一次 `./install.sh`。

- 想改通用配置：在个人电脑上改，或者直接在 GitHub 网页上改，其他电脑再 pull。
- 只是某台电脑需要的东西：写进那台电脑的 `~/.zshrc`。
- 公司电脑不需要登录个人 GitHub 账号：仓库公开的话用 HTTPS clone；私有的话，在 GitHub 上给仓库加一个只读的 deploy key。
- `install.sh` 最后会检查仓库是否干净。如果公司电脑上出现了未提交的修改，说明某个程序改到了链接过去的文件，用 `git diff` 看看改了什么，再 `git checkout -- <文件>` 撤销，或者把那个改动挪到 `~/.zshrc`。

## 回滚

所有配置都在 git 里：

```sh
git log --oneline              # 找到想回去的版本
git checkout <提交> -- <文件>   # 只恢复某个文件
git revert <提交>               # 撤销某次提交
```

软链接的配置恢复后立即生效，不需要再运行什么。

`~/.zshrc` 不在 git 里，被 `install.sh` 改动前会备份到 `~/.dotfiles-backup/<时间>/.zshrc`。

## 恢复 install.sh 之前的配置

`install.sh` 每次运行时，被替换掉的东西都放在 `~/.dotfiles-backup/<时间>/` 里，目录结构和 home 目录一样：

- `.zshrc`：改动前的 `~/.zshrc` 内容
- 其他文件和目录：被软链接替换掉的原有配置，比如 `.config/nvim`
- `<名字>.symlink-target`：如果原来就是软链接（包括 `~/.zshrc`），备份的是它真正指向的位置，比如旧仓库里的某个目录。恢复时把它重新链接过去即可

```sh
# 1. 恢复 ~/.zshrc（<时间> 换成对应的备份目录）
cp ~/.dotfiles-backup/<时间>/.zshrc ~/.zshrc

# 2. 去掉软链接，再把备份里对应的文件挪回原处
rm ~/.zshrc.shared ~/.config/starship.toml ~/.config/nvim ~/.config/wezterm ~/.config/herdr
rm ~/.dotfiles
```

agent 规则文件（`~/.claude/CLAUDE.md` 等）是本机文件：删掉两行标记和它们之间的内容即可，改动前的版本在备份目录里。

新开一个终端就回到原来的样子了。Brewfile 装的软件不会影响原来的配置，想卸载就逐个 `brew uninstall`。

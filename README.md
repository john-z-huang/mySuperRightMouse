# 我的超级右键 · mySuperRightMouse

在 Finder 当前文件夹的空白处右键，选择「新建空白文件」，即可创建 `.txt`、`.md`、`.csv`、`.json` 或 `.yaml`。自定义入口接受带扩展名的文件名。右键文件、文件夹或窗口空白处还可以复制 Shell 可用的绝对路径，或在“终端”中进入对应目录。

## 在 Xcode 构建

1. 打开 `mySuperRightMouse.xcodeproj`。
2. 选择 `mySuperRightMouse` scheme 和 `My Mac` 运行目标。
3. 按 `⌘B`。Xcode 会构建应用和 Finder Sync 扩展，并把扩展嵌入 `mySuperRightMouse.app`。

本地构建使用 Xcode 的 **Sign to Run Locally**，可直接在 macOS 14 或更新版本上构建和安装。本项目使用 macOS 自带的 Perl 和系统框架，无需下载第三方依赖。

Xcode 默认将构建数据保存在 `~/Library/Developer/Xcode/DerivedData/`。本地构建脚本将产物写到仓库内的 `DerivedData`：Release App 位于 `DerivedData/Build/Products/Release/mySuperRightMouse.app`。本次 Debug 构建的 App 位于 `DerivedData/Build/Products/Debug/mySuperRightMouse.app`，在当前工作区的绝对路径是 `/Users/johannyellow/Documents/GitHub/local-tools/mySuperRightMouse/DerivedData/Build/Products/Debug/mySuperRightMouse.app`。

在仓库根目录为当前 Mac 构建可安装的 Release App：

```bash
/bin/bash Scripts/build-local.sh
```

本机上两次耗时约 80–98 秒的构建记录显示，主要等待发生在 Xcode 的 `ClangStatCache` 步骤。脚本只为本机构建设置 `SDK_STAT_CACHE_ENABLE=NO` 跳过该缓存生成，并只编译当前 Mac 的架构；首次构建仍需生成 Swift 模块缓存。发布通用安装包时使用下文的 `Scripts/package-release.sh`，它会构建并核对双架构 App。

## 安装构建产物

下载安装镜像后，双击打开 `.dmg`，把 `mySuperRightMouse.app` 拖到同一窗口里的 `Applications`（应用程序）快捷入口。然后在「应用程序」里**双击启动一次**，Finder 右键扩展才会加载。若系统要求启用访达扩展，请在「系统设置 → 通用 → 登录项与扩展」中启用「我的超级右键」。[使用说明](Documentation/使用说明.md)

已有同一应用的旧版时，也可以从仓库根目录运行安装脚本，以替换旧版、备份旧应用并刷新 Finder 扩展注册。

```bash
/bin/bash Scripts/install-app.sh "$PWD/DerivedData/Build/Products/Release/mySuperRightMouse.app"
```

若 Xcode Debug 构建和 `/Applications` 中的 App 曾同时注册 Finder 扩展，可手动查看并注销过期记录。先运行 `/bin/bash Scripts/cleanup-finder-extension.sh --list`，再按输出中旧 Debug 扩展的完整 `.appex` 路径运行 `--remove`。脚本只注销指定注册记录，不删除 App 或构建文件；[详细步骤](Documentation/使用说明.md#清理过期的-finder-扩展注册记录)。

测试右键菜单时，在 Finder 中打开一个普通、本机可写的文件夹。在 Xcode 中直接运行宿主应用时，若没有待处理的 Finder 请求，宿主会自行退出。

路径转义测试可在仓库根目录运行：

```bash
/bin/bash -c '/bin/mkdir -p DerivedData/TestsModuleCache && /usr/bin/swiftc -module-cache-path DerivedData/TestsModuleCache Sources/Shared/Request.swift Tests/ShellPathTests.swift -o /tmp/mySuperRightMouse-ShellPathTests && /tmp/mySuperRightMouse-ShellPathTests'
```

## 打包和发布

创建 `v1.2` 标签后，可用 `/bin/bash Scripts/package-release.sh v1.2` 构建 DMG。脚本使用 Xcode 归档 App，并检查镜像和应用程序的隐私、架构及签名。[发布流程](Documentation/发布流程.md)

## 源码位置

| 路径 | 内容 |
| --- | --- |
| `Sources/App/` | 接收文件创建请求、显示自定义文件名对话框 |
| `Sources/FinderExtension/` | Finder 文件、文件夹及空白处右键菜单和扩展权限配置 |
| `Sources/Shared/Request.swift` | 扩展和宿主应用共用的请求格式 |
| `Sources/Shared/create-empty-file.pl` | 文件名校验、0 字节创建以及原子防覆盖 |
| `Sources/Shared/Resources/` | 中英文应用名 |
| `Scripts/install-app.sh` | 安装构建好的 App 并注册 Finder 扩展 |
| `Scripts/build-local.sh` | 构建当前 Mac 架构的 Release App |
| `Scripts/cleanup-finder-extension.sh` | 列出并手动注销旧 Finder 扩展注册记录 |
| `Scripts/package-release.sh` | 构建并校验发布用的 macOS 安装包 |
| `Scripts/audit-dmg.py` | 检查磁盘映像、安装入口和 App 文件中的个人信息 |

同名时会使用 `未命名 (2).md`、`未命名 (3).md` 等文件名。自定义命名支持中文和空格，去掉首尾空白，使用 Unicode NFC，并将扩展名转成小写。

## 版本管理

交付目录已经初始化为本地 Git 仓库，可直接在 `main` 上继续开发。源码 ZIP 是仓库提交的文件快照。

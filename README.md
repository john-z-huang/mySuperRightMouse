# 我的超级右键 · mySuperRightMouse

在 Finder 当前文件夹的空白处右键，选择「新建空白文件」，即可创建 `.txt`、`.md`、`.csv`、`.json` 或 `.yaml`。自定义入口接受带扩展名的文件名。

## 在 Xcode 构建

1. 打开 `mySuperRightMouse.xcodeproj`。
2. 选择 `mySuperRightMouse` scheme 和 `My Mac` 运行目标。
3. 按 `⌘B`。Xcode 会构建应用和 Finder Sync 扩展，并把扩展嵌入 `mySuperRightMouse.app`。

本地构建使用 Xcode 的 **Sign to Run Locally**，可直接在 macOS 14 或更新版本上构建和安装。本项目使用 macOS 自带的 Perl 和系统框架，无需下载第三方依赖。

也可以在仓库根目录构建，并把产物写到 `DerivedData/Build/Products/Release/mySuperRightMouse.app`。

```bash
/bin/bash -c 'exec /usr/bin/xcodebuild -project mySuperRightMouse.xcodeproj -scheme mySuperRightMouse -configuration Release -destination "platform=macOS" -derivedDataPath DerivedData build'
```

## 安装构建产物

构建完成后，可将 `.app` 放入「应用程序」，再在系统设置中的 Finder 扩展列表启用「我的超级右键」。已有同一应用的旧版时，可从仓库根目录运行安装脚本，以替换旧版、备份旧应用并刷新 Finder 扩展注册。

```bash
/bin/bash Scripts/install-app.sh "$PWD/DerivedData/Build/Products/Release/mySuperRightMouse.app"
```

测试右键菜单时，在 Finder 中打开一个普通、本机可写的文件夹。在 Xcode 中直接运行宿主应用时，若没有待处理的 Finder 请求，宿主会自行退出。

## 源码位置

| 路径 | 内容 |
| --- | --- |
| `Sources/App/` | 接收文件创建请求、显示自定义文件名对话框 |
| `Sources/FinderExtension/` | Finder 空白处右键菜单和扩展权限配置 |
| `Sources/Shared/Request.swift` | 扩展和宿主应用共用的请求格式 |
| `Sources/Shared/create-empty-file.pl` | 文件名校验、0 字节创建以及原子防覆盖 |
| `Sources/Shared/Resources/` | 中英文应用名 |
| `Scripts/` | Finder 扩展安装和 Automator 快速操作生成、安装脚本 |

同名时会使用 `未命名 (2).md`、`未命名 (3).md` 等文件名。自定义命名支持中文和空格，去掉首尾空白，使用 Unicode NFC，并将扩展名转成小写。

## Automator 快速操作

如果也要保留「右键单个文件夹」的入口，可以重新生成 `.workflow`。生成脚本使用 Python 3.9 或更新版本，工作流程复用 `Sources/Shared/create-empty-file.pl`。

```bash
/bin/bash -c 'exec /usr/bin/python3 Scripts/build-quick-actions.py'
/bin/bash Scripts/install-quick-actions.sh "$PWD/dist/mySuperRightMouse-快速操作"
```

若系统已有内容不同的同名快速操作，安装脚本会提示冲突。可以在 `~/Library/Services` 手动管理对应的 `.workflow` 文件。

## 版本管理

交付目录已经初始化为本地 Git 仓库，包含一个可供继续开发的初始提交。源码 ZIP 是该提交的文件快照。本地仓库中的 `main` 分支和初始提交可直接作为后续版本的起点。

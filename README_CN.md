# QuickNumpad

[English](README.md) · [在线试玩](https://bingmang.github.io/quick-numpad/) · [下载 macOS 安装包](https://github.com/Bingmang/quick-numpad/releases/latest)

QuickNumpad 是一款为 MacBook 设计的菜单栏小工具。录入金额、订单号或一整列数据时，左手按住 **左 Option（⌥）**，右手就能在字母区输入数字。松开 Option，即可继续打字。

## 试一试

打开[在线原型](https://bingmang.github.io/quick-numpad/)，完成或跳过引导，点击试打框即可体验。授权弹窗为演示，按键仅在网页内生效。也可以下载[单文件原型](prototype/index.html)，用浏览器在本地打开。

使用默认键位，按住 **左 ⌥** 再按 `H J K`，就能输入 `456`。按 `Y U I` 则输入 `789`。

```text
Y U I   →   7 8 9
H J K   →   4 5 6
N M ,   →   1 2 3
空格    →   0
```

例如要输入 `149.50`，按住 **左 ⌥**，依次按 `N H I . J 空格`。`.` 输入小数点，`Return` 对应小键盘 Enter。

## 安装

支持 **macOS 13 Ventura 及以上版本**。Apple 芯片与 Intel Mac 使用同一个安装包。

1. 打开 [最新 Release](https://github.com/Bingmang/quick-numpad/releases/latest)，下载 `.dmg`。
2. 打开磁盘映像，把 **QuickNumpad** 拖进「应用程序」，再从「应用程序」启动。
3. 跟随首次引导，在「系统设置 → 隐私与安全性 → 辅助功能」中允许 QuickNumpad。若应用提示需要「输入监控」，也请按引导开启。启动后可以在菜单栏找到 QuickNumpad。

安装包目前使用临时签名，尚未经过 Apple 公证。如果 macOS 拦截首次启动，可在尝试打开后前往「系统设置 → 隐私与安全性」，查看是否有「仍要打开」选项。 [Apple 关于打开身份不明开发者应用的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)

## 按自己的习惯设置

- **改绑数字键。** 点击菜单栏图标，打开「设置 → 键位」。可以选择 J、K 或左手 D 预设，也可以点任意数字，再按要绑定的物理键。
- **更换触发键。** 在「触发方式」里选择修饰键。新配置默认使用左 Option，已有配置可在此切换。
- **连续录入。** 在「触发方式」开启锁定模式后，双击触发键或按 `⌃⌥N` 进入锁定，按 `Esc` 退出。
- **在指定应用中暂停。** 在「通用」中添加要排除的应用。这里也可以关闭键位浮层或设置登录时启动。

QuickNumpad 按物理位置识别键位，默认发送小键盘键码，也可以在「键位」中切换为主键盘数字输出。按键事件仅在本机处理，应用不记录按键，也不通过网络发送按键。

## 从源码构建

需要带 Swift 6 的 Xcode 或 Xcode Command Line Tools。

```sh
git clone https://github.com/Bingmang/quick-numpad.git
cd quick-numpad
swift test
./scripts/build-dmg.sh
```

构建后的 DMG 位于 `dist/`。如果只想构建应用，运行 `./scripts/build-app.sh`，再打开 `dist/QuickNumpad.app`。

[产品设计稿](docs/design.md)

## 许可协议

版权所有 © 2026 Bingmang。你可以安装和使用 QuickNumpad、查看源码，并为自己构建或修改。除许可证中说明的权利外，再分发、转售或公开发布改版须事先取得书面许可。以英文许可证正文为准。 [QuickNumpad 许可证](LICENSE)

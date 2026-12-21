# 自用Quickshell配置
~~vide coding产物~~

## 一键安装

目前安装器支持 Arch Linux 及其衍生版的 x86-64 环境。它会完整升级系统、
安装本配置使用的 Qt/Quickshell、Niri、字体及外部命令，随后从官方标签源码
构建并安装固定版本
[qml-niri v0.2.1](https://github.com/imiric/qml-niri/releases/tag/v0.2.1)。

从 GitHub 一行安装：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/LengineerC/lc_qs_niri/main/install.sh)
```

已经克隆仓库时：

```bash
chmod +x install.sh
./install.sh
```

配置会安装到 `~/.config/quickshell/lc_qs_niri`。如果目标目录已存在，安装器
会先将它移动到同级的带时间戳备份；Shell 的设置和主题状态保存在 XDG state
目录，不会因替换配置源码而被清除。若 Niri 已有 `config.kdl`，安装器只会在
`niri/lc_qs_niri/` 中新建自动启动片段，并在主配置末尾增加一条 `include`，
不会写入其他 Niri 配置内容。已有自动启动项时不会重复添加。

可选参数：

```text
--no-packages    跳过 pacman 安装和系统升级
--tlp-only       只安装 TLP 依赖并启用电源策略服务
--no-qml-niri    跳过 qml-niri v0.2.1 构建安装
--no-autostart   不配置 Niri 自动启动
--no-start       安装完成后不立即启动
--source DIR     使用指定的本地配置源码目录
```

安装器默认安装 `tlp` 和 `tlp-pd`，并在 pacman 完成安装后启用对应服务。
如果系统已有 `power-profiles-daemon`，pacman 会询问是否替换。使用 `--no-packages`
时保留已有的电源管理服务。NetworkManager 或 Bluetooth 未运行时，安装器会给出提示。

## 1. 运行环境

### 必需组件

| 组件 | 用途 |
| --- | --- |
| Niri | Wayland 合成器、工作区/窗口同步、显示器控制和电源菜单注销 |
| Quickshell | 加载整个 QML Shell，并提供通知、托盘、MPRIS、PipeWire、UPower、PAM、Bluetooth 和 IPC 接口 |
| Qt 6 QML | `QtQuick`、Controls、Layouts、Effects、Shapes、Dialogs 等界面模块 |
| qml-niri | 提供 `import Niri`，同步 Niri 工作区、窗口和 Overview 状态 |
| D-Bus | 通知、托盘、蓝牙、MPRIS、UPower 和电源策略等服务的通信基础 |
| Nerd Fonts | 正确显示 Bar、按钮和天气等模块中的 Nerd Font 图标 |

需要保证 Quickshell 运行于 Niri 会话中，并且环境变量 `NIRI_SOCKET`
可用。可以这样检查：

```bash
test -n "$NIRI_SOCKET" && printf '%s\n' "$NIRI_SOCKET"
qs --version
niri --version
```

qml-niri 必须位于 Qt 6 的 QML 导入路径中，例如：

```text
/usr/lib/qt6/qml/Niri/qmldir
```

若启动时出现 `module "Niri" is not installed`，请按照
[qml-niri](https://github.com/imiric/qml-niri) 的安装说明安装插件，或者设置
`QML_IMPORT_PATH` 指向包含 `Niri` 目录的上级目录。

### 外部命令与服务

| 命令或服务 | 对应功能 | 缺失时的影响 |
| --- | --- | --- |
| `niri` | 显示器调整、注销 | 显示器管理和注销不可用 |
| `python3` | 剪切板历史、壁纸缩略图脚本 | 剪切板历史和壁纸总览不可用 |
| `wl-copy`、`wl-paste` | 监听、恢复、清空剪切板 | 剪切板模块不可用 |
| `magick` | 生成壁纸总览缩略图 | 原壁纸仍可显示，但总览没有缩略图 |
| `matugen` | 从壁纸或颜色生成 Material 3 主题 | 自动主题取色不可用 |
| `nmcli`、NetworkManager | Wi-Fi 扫描、开关和连接 | 网络面板中的 Wi-Fi 功能不可用 |
| BlueZ | 蓝牙扫描、配对、连接和开关 | 蓝牙功能不可用 |
| PipeWire、WirePlumber | 音量、麦克风和音频设备选择 | 音频模块不可用 |
| UPower | 电池、电源状态和健康信息 | 电池模块无法读取电源信息 |
| power-profiles-daemon 或 tlp-pd | 省电、平衡、性能模式 | 无法切换电源策略 |
| `sensors` | CPU 温度 | 系统监视器仍可用，但温度显示为不可用 |
| `ps`、`kill` | 进程列表和结束进程 | 系统监视器的进程管理不可用 |
| `cava` | 媒体面板波形可视化 | 播放控制仍可用，但没有动态波形 |
| `curl` | Open-Meteo 天气与地点查询 | 天气模块无法刷新 |
| `fastfetch` | 获取系统信息 | 侧边栏和锁屏无法显示小组件 |
| PAM | 锁屏密码验证 | 锁屏无法验证系统密码 |
| `systemctl` | 关机、重启、挂起 | 相应电源操作不可用 |
| `id`、`getent` | 用户名、UID 和用户资料 | 用户信息与用户进程分类不完整 |
| AccountsService | 可选的系统头像来源 | 可以继续使用设置中的自定义头像 |

天气功能还需要访问以下 HTTPS 服务：

```text
https://api.open-meteo.com
https://geocoding-api.open-meteo.com
```

### 电源管理

在设置窗口侧栏打开「电源管理」，也可以从 Bar 的电池弹窗进入。
页面整合 UPower 的电池信息、当前电源策略和 TLP 状态，并显示硬件公开的充电阈值。
两个入口操作的是同一套电源策略。

已经装好 Quickshell 配置时，可以只安装电源管理依赖。确认 pacman 的替换提示后，
安装器会切换到 `tlp.service` 和 `tlp-pd.service`，并保留现有 Quickshell 配置。

```bash
./install.sh --tlp-only
```

### 字体

默认界面字体和图标字体分别为：

```text
JetBrainsMono Nerd Font
Symbols Nerd Font
```

缺少图标字体时，界面会出现方框或空白字符。界面正文字体可以在设置窗口中
修改，但 `Symbols Nerd Font` 仍建议安装。

### Caelestia Blob 原生插件

> 模块已经存在，不需要重新构建，如需自己构建需自行修改路径并下拉Caelestia仓库

`Caelestia/Blobs/` 已包含 x86-64 原生插件，因此普通 x86-64 Arch 环境通常
不需要额外构建。Bar 通过 `Quickshell.shellPath()` 动态定位并加载
`native/caelestia-blobs/BarBlobSurface.qml`，由这个真实文件使用相对路径
导入插件，避开 `qs:` 虚拟路径对原生插件查找的限制。移动配置目录或更换
用户名无需修改导入路径，也无需额外设置 `QML_IMPORT_PATH` 来加载 Blob 插件。

若架构或 Qt ABI 不一致，需要准备：

```text
cmake、ninja、C++20 编译器、Qt 6 Core/Qml/Quick/ShaderTools
```

然后依据 `native/caelestia-blobs/CMakeLists.txt` 重新编译。该构建文件还会
读取工作区中的 `caelestiashell/plugin/src/Caelestia/Blobs` 源码。

## 2. 独立界面

Launcher IPC 在当前显示器打开居中的 Spotlight。Dock 启动器也打开 Spotlight，
Bar 左侧系统图标打开小型应用面板。
剪切板快捷键和 IPC 直接展开当前显示器的 Bar 剪切板面板。系统监视器保留独立窗口。

### `launcher`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call launcher open` | 在当前显示器打开 Spotlight |
| `qs ipc call launcher close` | 关闭应用启动器 |
| `qs ipc call launcher toggle` | 切换应用启动器显示状态 |
| `qs ipc call launcher visible` | 返回当前是否显示 |

### `spotlight`

`qs ipc call spotlight toggle` 直接打开或关闭 Spotlight。`Tab` 展开四圆菜单，
再按 `Tab` 或方向键选择应用、命令、剪贴板和文件。`Ctrl+0` 回到综合搜索，
`Ctrl+1` 至 `Ctrl+4` 直接切换四个模式，`Ctrl+K` 打开网页搜索。
网页搜索引擎可在「快速设置 → Spotlight」切换为 Google、Bing 或百度。

- 输入 `>` 打开命令面板，或输入 `/calc`、`/fx`、`/time`、`/map`
  进入对应工具。`qs ipc call spotlight openMode files` 可直接进入文件搜索。
- 文件搜索依赖 `fd`，默认从主目录按名称或路径搜索。回车打开文件或进入文件夹，
  `Ctrl+Enter` 定位到文件管理器。
- 剪贴板回车恢复历史，`Shift+Enter` 复制后保留窗口。汇率换算使用
  Frankfurter，输入金额和币种后按回车获取参考汇率，再按回车复制结果。

### `clipboard`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call clipboard open` | 展开当前显示器的 Bar 剪切板面板 |
| `qs ipc call clipboard close` | 收起剪切板面板 |
| `qs ipc call clipboard toggle` | 切换 Bar 剪切板面板的显示状态 |
| `qs ipc call clipboard visible` | 返回当前是否显示 |

### `systemMonitor`

目标名称区分大小写。

| 命令 | 说明 |
| --- | --- |
| `qs ipc call systemMonitor open` | 打开系统监视器 |
| `qs ipc call systemMonitor close` | 关闭系统监视器 |
| `qs ipc call systemMonitor toggle` | 切换系统监视器显示状态 |
| `qs ipc call systemMonitor visible` | 返回当前是否显示 |

### `settingsWindow`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call settingsWindow open` | 打开设置窗口 |
| `qs ipc call settingsWindow close` | 关闭设置窗口 |
| `qs ipc call settingsWindow toggle` | 切换设置窗口显示状态 |
| `qs ipc call settingsWindow visible` | 返回当前是否显示 |
| `qs ipc call settingsWindow quickSettings` | 打开快速设置页面 |
| `qs ipc call settingsWindow system` | 打开网络、蓝牙和音频页面 |
| `qs ipc call settingsWindow style` | 打开 Style 页面 |
| `qs ipc call settingsWindow displays` | 打开显示器页面 |
| `qs ipc call settingsWindow dock` | 打开 Dock 设置页面 |
| `qs ipc call settingsWindow power` | 打开电源管理页面 |

### `dock`

Dock 会在每个显示器上创建实例，默认关闭。开启后固定在所选屏幕边缘，并与 Niri 的窗口状态同步。

| 命令 | 说明 |
| --- | --- |
| `qs ipc call dock status` | 返回显示状态、位置、项目数和固定列表 JSON |
| `qs ipc call dock setEnabled true` | 显示 Dock |
| `qs ipc call dock setEnabled false` | 隐藏 Dock |
| `qs ipc call dock setAutoHide true` | 开启自动隐藏，移到所选屏幕边缘显示 |
| `qs ipc call dock setPosition bottom` | 设置位置，支持 `top`、`bottom`、`left`、`right` |
| `qs ipc call dock pin firefox` | 固定应用，接受 desktop ID、启动类或应用名 |
| `qs ipc call dock unpin firefox` | 取消固定 |
| `qs ipc call dock launch firefox` | 启动应用，或聚焦/循环其已有窗口 |

- 左键：先恢复该应用的所有最小化窗口；其余情况下启动应用或在其窗口间切换。
- 中键：关闭该应用的当前焦点窗口。
- 右键：打开新窗口、固定/取消固定、关闭窗口或关闭全部窗口，按应用状态显示。
- 长按已固定的图标后可拖动排序；分隔线将固定应用和运行中的临时应用分成两组。
- Dock 会在 Niri 的 Overview 中收起。自动隐藏默认关闭并保留固定空间，开启后 Dock 随鼠标到达边缘而浮现，窗口布局空间保持完整。
- 设置页 **Dock** 可搜索并固定应用，以及调整位置、图标大小、悬停放大和运行应用显示。Dock 与 Bar 同侧时会让开 Bar，应用过多时可沿 Dock 滚动。
- 普通样式跟随 Matugen 配色和亮暗主题。开启 Bar 的磨砂玻璃后，Dock 和右键菜单使用同一套玻璃配色，模糊范围限定在各自的圆角区域。
- 悬停放大时，鼠标附近的图标逐渐放大并自动拉开间距。悬停在运行中的应用上可选中并切换其窗口。窗口缩略图需要 niri 支持 Wayland 单窗口捕获协议，并在首次使用时通过 `cc`、`pkg-config`、`wayland-scanner`、Wayland 协议定义及 `libpng` 构建辅助程序。无法取图时，窗口标题仍可点击切换。
- 配置保存在 `$XDG_STATE_HOME/quickshell/lc_qs_niri/settings.json` 的 `dock*` 字段中。

## 5. 锁屏

### `lock`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call lock open` | 锁定会话 |
| `qs ipc call lock isLocked` | 返回当前是否处于锁屏状态 |

## 6. 媒体控制

### `media`

命令作用于当前活动的 MPRIS 播放器。

| 命令 | 说明 |
| --- | --- |
| `qs ipc call media playPause` | 播放或暂停 |
| `qs ipc call media previous` | 上一首 |
| `qs ipc call media next` | 下一首 |
| `qs ipc call media pauseAll` | 暂停所有支持暂停的播放器 |

## 7. 通知

### `notifications`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call notifications open` | 在当前聚焦的显示器上打开通知面板 |
| `qs ipc call notifications close` | 关闭通知面板 |
| `qs ipc call notifications toggle` | 在当前聚焦的显示器上切换通知面板 |
| `qs ipc call notifications visible` | 返回通知面板是否显示 |
| `qs ipc call notifications status` | 返回未读数、弹出数、历史数和勿扰状态 JSON |
| `qs ipc call notifications markAllRead` | 将所有通知标记为已读 |
| `qs ipc call notifications clearHistory` | 清空通知历史 |
| `qs ipc call notifications setDoNotDisturb true` | 开启勿扰模式 |
| `qs ipc call notifications setDoNotDisturb false` | 关闭勿扰模式 |

Quickshell 会注册 `org.freedesktop.Notifications`。同时运行其他通知守护进程
可能导致注册失败，需要保证同一会话中只有一个通知服务端。

## 8. 壁纸

### `wallpaper`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call wallpaper set "/path/image.jpg"` | 设置指定壁纸 |
| `qs ipc call wallpaper next` | 下一张壁纸 |
| `qs ipc call wallpaper previous` | 上一张壁纸 |
| `qs ipc call wallpaper random` | 随机壁纸 |
| `qs ipc call wallpaper setDirectory "/path/wallpapers"` | 修改壁纸目录 |
| `qs ipc call wallpaper status` | 返回当前路径、目录、数量和自动取色状态 JSON |

壁纸总览扫描以下扩展名：

```text
jpg、jpeg、png、webp
```

## 9. 主题

在 **设置 → 风格 → 主题配色** 选择取色来源。

- **壁纸取色** 随壁纸更新配色。切回自定义时可以继续使用上次选定的源色。
- **自定义** 支持预设色、取色器或六位 HEX 输入。Matugen 根据源色和取色样式生成对应的亮色、暗色主题，并沿用已有的应用模板同步。更换壁纸会保留源色。
- **微调配色** 可直接指定 Shell 的主色、辅助色、点缀色和对应底色。两种来源都支持微调。亮色和暗色分别保存，换壁纸或取色样式时仅更新未修改的颜色。点击色块旁的还原图标恢复一项，点击「重置」恢复当前模式的全部微调。微调不写入第三方应用模板。

点击色块打开内置选择器，可切换 HEX、RGB、HSL 和 HSV。主题微调和屏幕圆角还支持 RGBA，A 的取值为 0 到 1，八位 HEX 使用 Qt 的 `#AARRGGBB` 顺序。Matugen 源色只使用不透明颜色。左上角并排显示原色和新色，点击可还原。按回车确认，按 Esc 取消。

### Niri 毛玻璃配色

如果 Niri 的主配置已包含 `include "matugen.kdl"`，可以让 QS 随毛玻璃开关切换配色。先把现有的 `~/.config/niri/matugen.kdl` 保存为同目录下的 `matugen-material.kdl`，再将 Matugen 配置中仅 `[templates.niri]` 的 `output_path` 改为 `~/.config/niri/matugen-material.kdl`。在原来的 `matugen.kdl` 中写入以下两行并重载 QS。

```kdl
// Managed by lc_qs_niri: Niri theme selection.
include "matugen-material.kdl" optional=true
```

QS 只管理带有上述标记的文件。开启毛玻璃时加载 `theme/niri-glass.kdl`，关闭时恢复最新的 Matugen 配色。切换配色不改写工作区或 Overview 设置。

### `theme`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call theme toggle` | 切换深色/浅色模式 |
| `qs ipc call theme setMode dark` | 切换为深色模式 |
| `qs ipc call theme setMode light` | 切换为浅色模式 |
| `qs ipc call theme setAccent "#89b4fa"` | 切换为自定义源色并生成主题 |
| `qs ipc call theme fromWallpaper "/path/image.jpg"` | 设置壁纸并切换为壁纸取色 |
| `qs ipc call theme setScheme scheme-tonal-spot` | 修改 Matugen 配色方案 |
| `qs ipc call theme status` | 返回模式、scheme、壁纸和生成状态 JSON |

`setScheme` 支持：

```text
scheme-content
scheme-expressive
scheme-fidelity
scheme-fruit-salad
scheme-monochrome
scheme-neutral
scheme-rainbow
scheme-tonal-spot
scheme-vibrant
```

## 10. 通用设置

### `settings`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call settings status` | 返回当前主要设置的 JSON |
| `qs ipc call settings setLanguage zh_CN` | 切换为简体中文 |
| `qs ipc call settings setLanguage en_US` | 切换为英语 |
| `qs ipc call settings setTimeFormat "HH:mm:ss"` | 设置 Qt 时间格式 |
| `qs ipc call settings setDateFormat "yyyy-MM-dd ddd"` | 设置 Qt 日期格式 |
| `qs ipc call settings setScreenCornersEnabled true` | 显示屏幕四周圆角 |
| `qs ipc call settings setScreenCornersEnabled false` | 隐藏屏幕四周圆角 |
| `qs ipc call settings setBarCornersEnabled true` | 显示 Bar 两端的连接圆角 |
| `qs ipc call settings setBarCornersEnabled false` | 隐藏 Bar 两端的连接圆角 |
| `qs ipc call settings setWallpaperFillMode PreserveAspectCrop` | 设置壁纸显示形式 |
| `qs ipc call settings reset` | 将全部 Shell 设置恢复默认值 |

`setWallpaperFillMode` 支持：

```text
Stretch
PreserveAspectFit
PreserveAspectCrop
Tile
TileVertically
TileHorizontally
Pad
```

注意：`settings reset` 会立即恢复所有设置默认值，包括语言、字体、缩放、
壁纸选项、天气位置和剪切板限制。

## 11. 显示器持久化

### `outputs`

| 命令 | 说明 |
| --- | --- |
| `qs ipc call outputs saveCurrent` | 将当前显示器状态写入持久化文件 |
| `qs ipc call outputs configPath` | 返回生成的 Niri `outputs.kdl` 路径 |
| `qs ipc call outputs statePath` | 返回内部显示器状态 JSON 路径 |
| `qs ipc call outputs persistentCount` | 返回已保存的显示器记录数量 |

显示器分辨率、刷新率、缩放、方向、位置、VRR 和启用状态的具体修改在设置
窗口中完成；IPC 当前只暴露保存与状态查询。

## 12. 侧边栏

### `leftsidebar`
| 命令 | 说明 |
| --- | --- |
| `qs ipc call leftsidebar open` | 打开左侧侧边栏 |
| `qs ipc call leftsidebar close` | 关闭左侧侧边栏 |
| `qs ipc call leftsidebar toggle` | 切换左侧侧边栏显示状态 |
| `qs ipc call leftsidebar isShown` | 返回左侧侧边栏的显示状态 |

### 桌面文件

桌面显示 `$XDG_STATE_HOME/lc_qs_niri/desktop` 内的文件和文件夹（默认 `~/.local/state/lc_qs_niri/desktop`，隐藏文件除外），目录不存在时会自动创建。此目录独立于系统的 `~/Desktop`，避免与 KDE 等桌面共享内容。旧 `~/Desktop` 的内容不会自动搬动，需要通过添加软链接重新加入。

- 在桌面空白处右键，选择添加文件或文件夹软链接；也可以从文件管理器拖入。普通文件和文件夹只创建软链接；`.desktop` 应用启动文件复制到专用桌面目录。原文件不移动，重名时自动添加编号。
- 双击普通文件使用默认应用打开；`.desktop` 显示应用名称和声明的图标，双击通过 `gio launch` 启动对应程序（已有 `.desktop` 软链接也支持）。拖动图标可以自由调整位置；空白处左键拖动可框选，Ctrl 点击可多选；拖动已选中的图标会移动整个选中组并保持相对间距，普通左键单击则只选中当前图标，拖动未选中的图标也只移动当前图标。在选中项上右键，“打开”和“移除桌面快捷方式”作用于全部选中项。不同显示器分别保存布局。
- 右键软链接可移除链接或重命名，原文件保留；重命名使用图标下方的临时输入框，Enter 保存、Esc 取消、点击其他位置提交；名称会校验空白、路径分隔符、控制字符、长度和重名。仅支持单个软链接，多选时不显示该入口；重名时不覆盖已有文件，重命名后保留图标位置。选中项包含普通文件时，软链接专用操作不可用，普通文件请通过“打开桌面文件夹”管理。
- `.desktop` 优先使用应用的主题图标或绝对路径图标；常见文档、PDF、表格、演示文稿、压缩包、音视频和代码按后缀匹配图标；图片（包括图片软链接）显示预览，读取失败时回退到文件图标；悬停可查看完整名称。
- 位置保存在 `$XDG_STATE_HOME/lc_qs_niri/desktop-positions.json`（默认 `~/.local/state/lc_qs_niri/desktop-positions.json`）；屏幕尺寸变化后会将图标限制在可见区域，且避开 bar。

空闲时目录内容每五秒自动刷新，桌面操作会立即处理，命令行删除桌面条目后会同步清理所有显示器上的位置记录；运行期间重命名会保留位置。软链接指向的原文件被删除后，桌面图标会显示失效标记并保留位置。打开文件时会解析链接并交给系统默认应用，失败原因会显示在桌面底部。

### Orbit 星环菜单

基于 [Nyxuri Orbit](https://github.com/ech678/Nyxuri) 的 Quickshell 移植，保留星环轨道、悬停胶囊扩张、引力连线、原版弹簧参数、48px 死区及 6° 角度滞后。配色跟随本配置主题，不依赖 GtkLayerShell。

- 触发按键统一由 Niri 的 `binds` 配置调用 IPC 控制，程序不内置前侧键监听；也可右键选择“星环菜单”。
- 呼出后以当前显示器内首次收到的鼠标位置为锚点，并避开屏幕边缘；尚未收到鼠标坐标时使用屏幕中心。窗口初始化和屏幕尺寸变化时会自动重新计算边界。
- 鼠标指向后点击或按住左键移动并松开执行；数字 1–8 直达、方向键选方向，Tab／滚轮轮转。
- 子菜单用右键、Backspace 或 Esc 返回；根菜单 Esc／右键关闭。
- 在设置侧栏的独立 **Orbit** 页面，展开“常用网站”或“系统工具与命令”卡片即可直接添加、修改、删除，无需弹窗。分组可分别保存或重置，折叠时保留未保存草稿；保存后下次呼出即生效。
- 默认菜单已移除系统工具的锁定项及壁纸的 Settings 项；已有旧配置会自动迁移，保留其他自定义内容。
- 在根菜单中央点击或直接输入文字进入搜索，支持中文输入法；Tab 切换搜索引擎、Enter 搜索、Esc 返回。
- 可在 Niri 的 `binds` 中自行绑定快捷键（先确认按键未被其他功能占用）：

```kdl
Mod+A repeat=false { spawn "quickshell" "-c" "lc_qs_niri" "ipc" "call" "orbit" "toggle"; }
Mod+MouseForward repeat=false { spawn "quickshell" "-c" "lc_qs_niri" "ipc" "call" "orbit" "toggle"; }
```

菜单首次启动自动写入 `$XDG_STATE_HOME/lc_qs_niri/orbit-menu.json`（默认 `~/.local/state/lc_qs_niri/orbit-menu.json`）。编辑后自动加载，格式错误时保留上次有效配置。根菜单支持 1–8 项，子菜单可留空、最多 8 项，支持 `children` 子菜单、`url` 网站、`command` 命令参数数组、`shell` 命令字符串，或内置 `action`。例如：

```json
{"items": [
  {"name": "终端", "desc": "打开 Kitty", "icon": "󰞷", "command": ["kitty"]},
  {"name": "工具", "icon": "󰘳", "children": [
    {"name": "设置", "action": "settings"},
    {"name": "桌面目录", "action": "desktop"}
  ]}
]}
```

内置 action：`terminal`、`settings`、`desktop`、`wallpaperNext`、`wallpaperRandom`、`lock`。`command` 通过参数数组启动，不经 shell；`shell` 使用 `sh -c`，可使用管道、重定向和环境变量，仅在执行该菜单项时运行。请填写实际安装的程序。原版的 scratchpad 脚本和 TOML 配置未移植，搜索输入使用 Qt 控件。来源与许可证见 `modules/orbit/NOTICE.md`。

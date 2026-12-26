# DockDivider

macOS Dock 栏分隔符工具 —— 一行空白缝，把 Dock 图标分组。

**当前版本：v0.1**

## 为什么需要它

macOS 的 Dock 没有内置的分隔符功能，应用图标只能一个挨一个排。它的偏好设置里其实支持 `spacer-tile` 这类空白项，但原生只提供两种宽度，且只能通过命令行写入，无法在界面里管理。

DockDivider 让你一键插入**不同宽度的原生空白缝**，纯配置、无图标、无边框，真正实现「一条缝」的分组效果。

## 截图

<img width="968" height="140" alt="image" src="https://github.com/user-attachments/assets/7c8e56a4-0716-4af0-8440-2011edae5357" />

## 界面

<img width="720" height="880" alt="image" src="https://github.com/user-attachments/assets/5ec54d03-ba34-4374-bbfa-d57250b9ff17" />

## 功能

- **6 档缝宽**，从左到右依次递增，按默认「1 段」估算：

  | 样式 | 宽度 | 底层实现 |
  |---|---|---|
  | 极细缝 | ≈ 1/2 图标宽 | 1 × `small-spacer-tile` |
  | 细缝 | ≈ 1 图标宽 | 1 × `spacer-tile` |
  | 中缝 | ≈ 1.5 图标宽 | `spacer-tile` + `small-spacer-tile` |
  | 标准缝 | ≈ 2 图标宽 | 2 × `spacer-tile` |
  | 宽缝 | ≈ 2.5 图标宽 | 2 × `spacer-tile` + `small-spacer-tile` |
  | 超宽缝 | ≈ 3 图标宽 | 3 × `spacer-tile` |

- **大小档位**：1 / 2 / 3 段，让所选样式成倍变宽。
- **重启 Dock**：手动重置 Dock 进程的兜底按钮。
- **最低功耗**：无后台常驻、无登录项、无网络；关窗即完全退出。分隔符本身是 Dock 配置里的一条记录，零进程、零消耗。

## 使用方法

1. 打开 App，单击任意样式 —— 对应宽度的空隙会插入 Dock（默认插在 Finder、启动台之后）。
2. **移动空隙**：在 Dock 里直接把空隙拖到任意位置。
3. **删除空隙**：把 Dock 里的空隙拖到桌面即可移除。
4. 「大小」下拉会在插入前成倍放大缝宽；「重启 Dock」可随时手动重启 Dock。

> 插入分隔符需要重启 Dock 才能显示，程序会自动完成，Dock 会闪一下，属正常现象。

## 实现原理

macOS 的 Dock 无法渲染自定义的线条或图片分隔符——任何拖进去的 `.app` 都会显示成带边框的方块图标。因此本项目**完全放弃 app 图标方案**，直接把原生 spacer 写入 Dock 的 `persistent-apps` 列表：

- `spacer-tile`：标准宽空白缝（1 个图标位）。
- `small-spacer-tile`：窄空白缝（标准的一半，约 1/2 图标位）。
- 半宽与全宽 tile 按顺序连续排列，即可组合出 1.5、2.5 等中间宽度；所有 tile 在一次写入中插入，Dock 只重启一次。

### 关于宽度

- `small-spacer-tile` 已经是原生最细的空白缝（约 1/2 图标位），无法再细到 1/4。
- `flex-spacer-tile` 是弹性撑满剩余空间的变体，不是更细的分隔符。
- `tile-width`、`spacer-tile-size` 等键在 macOS 27.3 的 Dock 中不存在，写入会被忽略。
- DockDivider 不修改全局 `tilesize`，因此不会改变其他 App 图标的大小。

核心模块：

| 文件 | 作用 |
|---|---|
| `DockDivider/AppDelegate.swift` | 窗口创建与定位（固定开在有 Dock 的主屏） |
| `DockDivider/PaletteView.swift` | 界面：样式网格、大小档位、重启按钮、操作说明 |
| `DockDivider/SeparatorFactory.swift` | 样式定义：缝宽类型、数量配比、宽度标注 |
| `DockDivider/DockSpacer.swift` | 读写 Dock plist、插入 spacer、重启 Dock |
| `tools/make_icons.py` | 生成 6 档「缝宽示意」预览图标 |

## 构建

环境：macOS，需安装 Python 3（仅用于生成图标资源）。

```bash
# 1) 生成样式预览图标
python3 tools/make_icons.py
python3 tools/make_appicon.py

# 2) 编译通用二进制（arm64 + x86_64）、组装 bundle、ad-hoc 签名
./build.sh

# 3) 生成 dmg 安装包
./make_dmg.sh
```

产物：
- `build/DockDivider.app` —— 可直接运行
- `dist/DockDivider-v0.1.dmg` —— 安装包

App 采用 ad-hoc 签名（无 Apple Developer 证书）。首次打开若被 Gatekeeper 拦截，在「系统设置 → 隐私与安全性」中点「仍要打开」，或执行：

```bash
xattr -cr /Applications/DockDivider.app
```

## 兼容性

- macOS 13.0 及以上
- Apple Silicon 与 Intel 双架构通用二进制

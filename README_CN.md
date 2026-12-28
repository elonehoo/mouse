# Mouse

[English](README.md) | [简体中文](README_CN.md)

一款使用 **Swift 6**、**IOKit**、**CoreGraphics** 与 **SwiftUI** 从零打造的原生、超轻量级 macOS 罗技 HID++ 2.0 鼠标改键与硬件控制工具，采用原生 macOS **Liquid Glass** 界面设计。

专为替代笨重的 Logitech Options+ 或容易内存泄漏的 Python/Qt 改键工具而生：**~3.6 MB** 安装包、**~19 MB** 常驻物理内存、**0% 空闲 CPU**，零遥测、无云端、无需登录账号。

---

## 核心特性

- **纯原生 macOS 低占用架构** — 直接调用 `IOKit.hid`、`CGEventTap` 与 `NSWorkspace` 系统事件通知，无 Python/Qt/Electron 运行时、无轮询循环；退出时自动还原（`undivert`）硬件按键，不卡键。
- **原生 Liquid Glass 菜单栏应用（`Mouse.app`）** — 无 Dock 图标安静常驻顶部菜单栏（`LSUIElement`），在 macOS 26/27 上采用顶部居中分段导航与原生 Liquid Glass 液态玻璃界面，在 macOS 14–15 上自动回退原生毛玻璃材质。
- **可视化改键与四向滑动手势** — 支持中键、前进/后退侧键、模式切换键、DPI 切换键、横向拇指滚轮/倾斜与拇指手势键；按住手势键可触发防误触笔画识别的四向滑动（上/下/左/右）。
- **分应用自动切换配置（Per-App Profiles）** — 基于 `NSWorkspace.didActivateApplicationNotification` 事件驱动，切到不同 App 自动切换专属按键映射。
- **原生 macOS 动作与自定义快捷键录制** — 内置调度中心（Mission Control）、应用窗口（App Exposé）、显示桌面、启动台、左右切换桌面（通过系统 Symbolic HotKey）、媒体键、鼠标键模拟，以及原生快捷键录制器。
- **完整 HID++ 2.0 硬件控制** — 实时电量与充电状态、DPI 滑块与快捷档位（`100–25600`）、MagSpeed 棘轮/自由滚动/SmartShift（`0x2110` & `0x2111`）及灵敏度调节、固件/系统滚轮反转（自动忽略 Mac 触控板与妙控鼠标）、Shift+滚轮横滚、休眠唤醒自动重连。
- **中 / 英 / 日三语实时切换** — 内置 **跟随系统 / 简体中文 / English / 日本語**，点击即切，无需重启。
- **一键迁移 Mouser 配置** — 可直接从 `~/Library/Application Support/Mouser/config.json` 导入既有按键映射与参数。

---

## 支持的鼠标型号

支持 **蓝牙低功耗（BLE）**、**Logi Bolt**、**Logi Unifying 优联**、**Lightspeed** 与 **USB 有线**连接：

| 系列 | 支持型号 | 专属能力 |
|---|---|---|
| **MX Master 系列** | MX Master 4、MX Master 3S、MX Master 3、MX Master 2S、MX Master | 3D 鼠标交互热点图、SmartShift、拇指滚轮、手势键（`0x01A0` / `0x00C3`）+ RawXY 四向滑动、200–8000 DPI |
| **MX Anywhere 系列** | MX Anywhere 3S、MX Anywhere 3、MX Anywhere 2S、MX Anywhere 2 | 自适应按键网格、SmartShift / 模式切换键（3 / 3S）、滚轮倾斜横滚、200–8000 DPI |
| **人体工学** | MX Vertical | 顶部独立 DPI 切换键（`0x00FD`）、中键与侧键、400–4000 DPI |
| **M 多设备系列** | M720 Triathlon、M650 Signature、M585 / M590 | M720 独立物理手势键（`0x00D0`）+ RawXY 滑动、滚轮倾斜、Unifying 优联按名称精准识别 |
| **G502 游戏系列** | G502 HERO、G502 LIGHTSPEED、G502 X / PLUS、G502 Proteus | 无 `REPROG_V4` 时自动通过 `ADJUSTABLE_DPI`（`0x2201`）建连，最高 25600 DPI + 标准键与滚轮倾斜映射 |
| **其它罗技 HID++ 2.0** | 通用兜底 | 自动探测硬件特性 + 标准按键与滚轮映射 |

---

## 环境要求

- **macOS 14.0+**（macOS 26/27 支持原生 Liquid Glass）
- **Swift 6.2+**（源码构建）
- 运行前请**关闭 Logitech Options+ 或 Mouser**（多个软件同时访问 HID++ 通道会产生冲突）

---

## 构建与安装 `Mouse.app`

```bash
# 克隆并运行单元测试
git clone https://github.com/elonehoo/mouse.git
cd mouse
swift test

# 构建发布版 -> dist/Mouse.app
chmod +x scripts/build_app.sh
./scripts/build_app.sh

# 或构建并直接安装到 /Applications/Mouse.app
./scripts/build_app.sh --install

# 启动
open /Applications/Mouse.app
```

### 提示：跨次编译保持 macOS 权限不丢失

默认脚本使用临时 ad-hoc 签名（`--sign -`），重新编译后签名哈希变化可能导致系统要求重新勾选权限。传入本机签名证书 SHA-1（通过 `security find-identity -v -p codesigning` 查看）即可稳定保留权限：

```bash
MOUSE_SIGN_IDENTITY="你的证书SHA1" ./scripts/build_app.sh --install
```

---

## macOS 权限说明

应用内均提供一键跳转授权引导，需要开启以下两项隐私权限：

1. **辅助功能（Accessibility）**（`系统设置 → 隐私与安全性 → 辅助功能`）— 用于 `CGEventTap` 拦截鼠标按键、反转滚轮与发送快捷键。
2. **输入监控（Input Monitoring）**（`系统设置 → 隐私与安全性 → 输入监控`）— macOS TCC 要求开启后才允许 `IOHIDDeviceOpen` 访问罗技 HID++ 2.0 硬件通道（电量、DPI、SmartShift、手势键）。

---

## 命令行（CLI）用法

仓库同时提供共享 `MouseCore` 引擎的轻量 CLI：

```bash
# 查看权限状态、罗技 HID 接口与内存占用
swift run mouse status

# 实机探测罗技鼠标 HID++ 2.0 特性、电量、DPI、SmartShift 与可编程按键
swift run mouse probe

# 生成默认配置至 ~/Library/Application Support/mouse/config.json
swift run mouse init-config

# 直接调节 DPI 或 SmartShift
swift run mouse set-dpi 1200
swift run mouse set-smartshift on 25
swift run mouse set-smartshift freespin

# 在终端直接运行无界面改键与手势引擎（Ctrl+C 自动还原按键）
swift run mouse run --verbose
```

---

## 配置文件位置

所有配置以明文 JSON 保存在本地：

```text
~/Library/Application Support/mouse/config.json
```

---

## 开源协议

[MIT](./LICENSE)

*Mouse 为独立开源项目，与 Logitech（罗技）无官方关联。*

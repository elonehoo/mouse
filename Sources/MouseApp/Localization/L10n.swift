import Foundation
import MouseCore

enum ResolvedLanguage: Sendable {
    case en
    case zhHans
    case ja

    static func resolve(_ preference: AppLanguage) -> ResolvedLanguage {
        switch preference {
        case .en: return .en
        case .zhHans: return .zhHans
        case .ja: return .ja
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
            if preferred.hasPrefix("zh") { return .zhHans }
            if preferred.hasPrefix("ja") { return .ja }
            return .en
        }
    }
}

struct L10n: Sendable {
    let lang: ResolvedLanguage

    init(preference: AppLanguage) {
        self.lang = ResolvedLanguage.resolve(preference)
    }

    private func t(_ en: String, _ zh: String, _ ja: String) -> String {
        switch lang {
        case .en: en
        case .zhHans: zh
        case .ja: ja
        }
    }

    // MARK: - Language Options

    func languageOptionLabel(_ option: AppLanguage) -> String {
        switch option {
        case .system: t("Follow System", "跟随系统", "システムに従う")
        case .zhHans: "简体中文"
        case .en: "English"
        case .ja: "日本語"
        }
    }

    // MARK: - Navigation & Sidebar

    var sectionProfiles: String { t("Profiles", "配置文件", "プロファイル") }
    var sectionDevice: String { t("Device", "设备设置", "デバイス") }
    var allApps: String { t("All Apps", "所有应用", "すべてのアプリ") }
    var allApplications: String { t("All Applications", "所有应用程序", "すべてのアプリケーション") }
    var activeProfileTooltip: String { t("Active foreground profile", "当前前台生效的配置", "現在アクティブなプロファイル") }
    var addAppProfile: String { t("Add App Profile…", "添加应用配置…", "アプリ別プロファイルを追加…") }
    var chooseApplication: String { t("Choose Application…", "从访达选择应用…", "アプリケーションを選択…") }
    var runningApps: String { t("Running Apps", "正在运行的应用", "実行中のアプリ") }
    var selectAppPanelTitle: String { t("Select Application for Per-App Profile", "选择要单独配置的应用程序", "プロファイルを作成するアプリを選択") }
    var resetMappingsToDefault: String { t("Reset Mappings to Default", "重置按键为默认", "割り当てをデフォルトに戻す") }
    var deleteProfile: String { t("Delete Profile", "删除配置", "プロファイルを削除") }

    var navButtonsTab: String { t("Buttons", "按键与手势", "ボタン") }
    var navPointScrollTab: String { t("Point & Scroll", "指针与滚轮", "スクロール") }
    var navGeneralTab: String { t("General", "通用", "一般") }
    var navPointScroll: String { t("Point & Scroll", "指针与滚轮", "ポイントとスクロール") }
    var navGeneral: String { t("General & Diagnostics", "通用与诊断", "一般と診断") }
    var toolbarPointScrollSubtitle: String { t("Pointer Speed & Scroll Wheel", "指针速度与滚轮模式", "ポインタ速度とスクロールホイール") }
    var toolbarGeneralSubtitle: String { t("Permissions & Diagnostics", "权限、语言与实时诊断", "権限・言語・診断") }

    // MARK: - Connection & Status

    var connected: String { t("Connected", "已连接", "接続済み") }
    var waiting: String { t("Waiting", "等待连接", "待機中") }
    var waitingEllipsis: String { t("Waiting…", "等待连接…", "接続待機中…") }
    var notConnected: String { t("Not Connected", "未连接", "未接続") }
    var noLogitechMouse: String { t("No Logitech Mouse", "未检测到罗技鼠标", "Logitech マウス未接続") }
    var turnOnMouse: String { t("Turn on your mouse", "请开启鼠标电源", "マウスの電源をオンにしてください") }
    var needsInputMonitoring: String { t("Needs Input Monitoring", "需要输入监控权限", "入力監視の権限が必要") }

    // MARK: - Permissions

    var inputMonitoringBannerTitle: String {
        t(
            "Input Monitoring Permission Required for Logitech HID++",
            "需要「输入监控」权限以连接罗技 HID++ 硬件通道",
            "Logitech HID++ 接続には「入力監視」の権限が必要です"
        )
    }
    var inputMonitoringBannerSubtitle: String {
        t(
            "Enable Mouse in Privacy & Security → Input Monitoring to read battery, DPI, SmartShift, and gesture button.",
            "请在「隐私与安全性 → 输入监控」中勾选 Mouse，以读取电量、DPI、SmartShift 与手势键。",
            "「プライバシーとセキュリティ → 入力監視」で Mouse を許可すると、バッテリー・DPI・SmartShift・ジェスチャーボタンが有効になります。"
        )
    }
    var grantInputMonitoring: String { t("Grant Input Monitoring…", "前往授权输入监控…", "入力監視を許可…") }

    var accessibilityBannerTitle: String {
        t(
            "Accessibility Permission Needed for Button Remapping",
            "需要「辅助功能」权限以启用按键重映射",
            "ボタン割り当てには「アクセシビリティ」の権限が必要です"
        )
    }
    var accessibilityBannerSubtitle: String {
        t(
            "Enable Mouse in Privacy & Security → Accessibility to activate button hooks and scroll inversion.",
            "请在「隐私与安全性 → 辅助功能」中勾选 Mouse，以启用按键拦截与滚轮反转。",
            "「プライバシーとセキュリティ → アクセシビリティ」で Mouse を許可してください。"
        )
    }
    var openSettingsButton: String { t("Open Settings…", "打开系统设置…", "システム設定を開く…") }

    // MARK: - Mouse Diagram & Buttons Editor

    func controlTitle(_ slot: DiagramControlSlot) -> String {
        switch slot {
        case .middle: t("Middle Button", "中键点击", "ミドルボタン")
        case .modeShift: t("Mode Shift", "模式切换键", "モードシフト")
        case .dpiSwitch: t("DPI Switch", "DPI 切换键", "DPI 切替ボタン")
        case .back: t("Back Button", "后退键", "戻るボタン")
        case .forward: t("Forward Button", "前进键", "進むボタン")
        case .thumbWheel: t("Horizontal Scroll", "横向滚轮 / 倾斜", "横スクロール")
        case .gesture: t("Gesture Button", "拇指手势键", "ジェスチャーボタン")
        }
    }

    func editorSubtitle(_ slot: DiagramControlSlot) -> String {
        switch slot {
        case .gesture:
            t(
                "Tap for one action, or hold the thumb button and flick up, down, left, or right",
                "点按触发一个动作，或按住拇指键并向上、下、左、右滑动触发手势",
                "クリックで単発アクション、長押ししながら上下左右にスライドしてジェスチャーを実行"
            )
        case .thumbWheel:
            t(
                "Assign actions or leave on Pass-through for native horizontal scrolling",
                "可映射为快捷动作，或保持「默认透传」使用原生横向滚动",
                "アクションを割り当てるか、標準の水平スクロール（パススルー）のままにできます"
            )
        case .modeShift:
            t(
                "Defaults to switching MagSpeed Ratchet and Free-Spin scroll modes",
                "默认用于在 MagSpeed 棘轮模式与自由滚动模式间切换",
                "デフォルトでは MagSpeed のラチェット／フリースピンを切り替えます"
            )
        case .dpiSwitch:
            t(
                "Top DPI switch button (MX Vertical) — map to Cycle DPI or any shortcut",
                "顶部 DPI 切换键（MX Vertical）— 可映射为循环切换 DPI 或任意快捷键",
                "上部の DPI 切替ボタン（MX Vertical）— DPI 切替や任意のショートカットを設定"
            )
        default:
            t(
                "Choose a built-in macOS action or record any custom keyboard shortcut",
                "选择内置 macOS 动作，或录制任意自定义快捷键",
                "組み込みの macOS アクションを選ぶか、カスタムショートカットを記録します"
            )
        }
    }

    var smoothHorizontalScroll: String { t("Smooth Horizontal Scroll", "原生横向滚动", "標準の水平スクロール") }
    var fourWaySwipesBadge: String { t("4-Way Swipes", "四向滑动", "4方向スワイプ") }
    var scrollLeftLabel: String { t("Scroll Left", "向左滚", "左スクロール") }
    var scrollRightLabel: String { t("Scroll Right", "向右滚", "右スクロール") }
    var tapActionLabel: String { t("Tap Action (Click)", "点按动作", "クリック動作") }
    var assignedActionLabel: String { t("Assigned Action", "绑定动作", "割り当てアクション") }
    var enableHoldSwipes: String { t("Hold & 4-Way Swipe Gestures", "启用按住四向滑动手势", "長押し4方向スワイプを有効化") }
    var thresholdLabel: String { t("Threshold", "触发距离", "しきい値") }
    var swipeUpLabel: String { t("Swipe Up ↑", "向上滑 ↑", "上スワイプ ↑") }
    var swipeDownLabel: String { t("Swipe Down ↓", "向下滑 ↓", "下スワイプ ↓") }
    var swipeLeftLabel: String { t("Swipe Left ←", "向左滑 ←", "左スワイプ ←") }
    var swipeRightLabel: String { t("Swipe Right →", "向右滑 →", "右スワイプ →") }
    var recordShortcut: String { t("Record Shortcut…", "录制快捷键…", "ショートカット記録…") }
    var quickPresetsHeading: String { t("QUICK PRESETS", "常用快捷预设", "クイックプリセット") }

    // MARK: - Shortcut Recorder

    func shortcutSheetTitle(_ buttonTitle: String) -> String {
        t("Custom Shortcut — \(buttonTitle)", "自定义快捷键 — \(buttonTitle)", "カスタムショートカット — \(buttonTitle)")
    }
    var recordKeysMode: String { t("Record Keys", "按键录制", "キーを記録") }
    var typeManuallyMode: String { t("Type Manually", "手动输入", "手動で入力") }
    var pressShortcutPlaceholder: String { t("Press any shortcut combination…", "请按下任意组合快捷键…", "ショートカットキーを押してください…") }
    var shortcutExampleHint: String { t("Example: Cmd+Shift+P, Ctrl+Opt+Left, Cmd+W", "示例：Cmd+Shift+P、Ctrl+Opt+Left、Cmd+W", "例: Cmd+Shift+P, Ctrl+Opt+Left, Cmd+W") }
    var validShortcut: String { t("Valid shortcut", "快捷键格式有效", "有効なショートカットです") }
    var invalidShortcutHint: String { t("Enter modifiers (Cmd/Ctrl/Opt/Shift) + key name", "请输入修饰键（Cmd/Ctrl/Opt/Shift）+ 按键名", "修飾キー (Cmd/Ctrl/Opt/Shift) + キー名を入力") }
    var clearButton: String { t("Clear", "清除", "クリア") }
    var cancelButton: String { t("Cancel", "取消", "キャンセル") }
    var saveButton: String { t("Save", "保存", "保存") }

    // MARK: - Point & Scroll Page

    var pointScrollTitle: String { t("Point & Scroll", "指针与滚轮", "ポイントとスクロール") }
    var pointScrollSubtitle: String {
        t(
            "Configure sensor DPI, MagSpeed wheel mode, SmartShift, and macOS scroll direction",
            "调整传感器 DPI、MagSpeed 滚轮模式、SmartShift 灵敏度与 macOS 滚动方向",
            "センサー DPI、MagSpeed ホイールモード、SmartShift、スクロール方向を設定"
        )
    }
    var dpiCardTitle: String { t("Pointer Speed (DPI)", "指针速度 (DPI)", "ポインタ速度 (DPI)") }
    var dpiCardSubtitle: String {
        t(
            "Adjust the tracking sensitivity of the optical sensor. Higher = faster pointer.",
            "调节光学传感器灵敏度，数值越高光标移动越快。",
            "光学センサーの感度を調整します。数値が高いほどポインタが速く動きます。"
        )
    }
    var presetsLabel: String { t("Presets:", "快捷档位：", "プリセット:") }

    var wheelCardTitle: String { t("Scroll Wheel & SmartShift", "滚轮模式与 SmartShift", "スクロールホイールと SmartShift") }
    var wheelCardSubtitle: String {
        t(
            "Switch between tactile ratchet scrolling, smooth free-spin, or automatic SmartShift.",
            "在段落感棘轮、丝滑自由滚动与自动 SmartShift 切换之间自由选择。",
            "クリック感のあるラチェット、滑らかなフリースピン、自動 SmartShift を切り替えます。"
        )
    }
    var ratchetMode: String { t("Ratchet", "棘轮模式", "ラチェット") }
    var freeSpinMode: String { t("Free-Spin", "自由滚动", "フリースピン") }
    var autoSmartShift: String { t("Auto SmartShift", "自动 SmartShift", "自動 SmartShift") }
    var autoDisengageSensitivity: String { t("Auto-Disengage Sensitivity", "自动解锁灵敏度", "自動解除の感度") }
    var ratchetScrollForce: String { t("Ratchet Scroll Force", "棘轮滚动阻力", "ラチェット抵抗力") }

    var scrollDirectionTitle: String { t("Scroll Direction & macOS Integration", "滚动方向与 macOS 适配", "スクロール方向と macOS 連携") }
    var scrollDirectionSubtitle: String {
        t(
            "Invert mouse scrolling independently of your MacBook trackpad.",
            "独立反转外接鼠标滚动方向，不影响 Mac 触控板自然滚动。",
            "Mac のトラックパッドに影響せず、マウスのスクロール方向のみを反転できます。"
        )
    }
    var invertVerticalTitle: String { t("Invert vertical scroll", "反转垂直滚动方向", "垂直スクロールを反転") }
    var invertVerticalSubtitle: String { t("Flip vertical wheel direction without affecting your trackpad", "仅反转鼠标滚轮上下方向，触控板保持不变", "トラックパッドに影響せず縦スクロールを反転") }
    var invertHorizontalTitle: String { t("Invert horizontal scroll", "反转水平滚动方向", "水平スクロールを反転") }
    var invertHorizontalSubtitle: String { t("Flip thumbwheel and Shift+wheel horizontal direction", "反转拇指滚轮与 Shift+滚轮的左右方向", "サムホイールと Shift+ホイールの左右方向を反転") }
    var ignoreTrackpadTitle: String { t("Ignore Mac Trackpad & Magic Mouse", "自动忽略 Mac 触控板与妙控鼠标", "Mac トラックパッドと Magic Mouse を無視") }
    var ignoreTrackpadSubtitle: String { t("Keep continuous trackpad gestures untouched by mouse settings", "保留触控板原生连续手势，不经过鼠标改键与反转处理", "トラックパッドの連続ジェスチャーを変更せずそのまま通します") }
    var shiftWheelTitle: String { t("Shift + Wheel horizontal scroll", "Shift + 滚轮横向滚动", "Shift + ホイールで水平スクロール") }
    var shiftWheelSubtitle: String { t("Hold Shift while scrolling vertically to scroll horizontally", "按住 Shift 滚动主滚轮即可转换为横向滚动", "Shift を押しながら縦ホイールを回すと横スクロールします") }
    var preferFirmwareInvertTitle: String { t("Prefer hardware firmware scroll inversion", "优先使用鼠标固件原生反转", "ハードウェアファームウェア反転を優先") }
    var preferFirmwareInvertSubtitle: String { t("Apply inversion directly on the mouse sensor when supported", "硬件支持时直接通过 HID++ 固件反转，延迟更低", "対応機種では HID++ で直接反転し、低遅延で動作します") }

    // MARK: - General & Diagnostics Page

    var generalTitle: String { t("General & Diagnostics", "通用与诊断", "一般と診断") }
    var generalSubtitle: String {
        t(
            "Language, startup behavior, macOS permissions, config migration, and live HID++ telemetry",
            "语言切换、开机自启、系统权限、配置迁移与实时硬件内存诊断",
            "言語設定、ログイン起動、macOS 権限、設定移行、ライブ診断"
        )
    }
    var languageCardTitle: String { t("Language", "界面语言", "表示言語") }
    var languageCardSubtitle: String {
        t(
            "Switch interface language immediately without restarting.",
            "切换后立即生效，无需重启应用。",
            "アプリを再起動せず即座に表示言語を切り替えます。"
        )
    }
    var displayLanguageLabel: String { t("Display Language", "显示语言", "表示言語") }

    var startupPermissionsTitle: String { t("Startup & Permissions", "启动与系统权限", "起動とシステム権限") }
    var startupPermissionsSubtitle: String { t("Mouse runs quietly in your menu bar without a Dock icon.", "Mouse 以无 Dock 图标模式安静常驻在顶部菜单栏。", "Mouse は Dock に表示されずメニューバーに常駐します。") }
    var startAtLoginTitle: String { t("Start at login", "登录时自动启动", "ログイン時に起動") }
    var startAtLoginSubtitle: String { t("Automatically launch Mouse when you log into macOS", "开机登录 macOS 后自动在后台运行 Mouse", "macOS ログイン時に自動でバックグラウンド起動します") }
    var accessibilityGranted: String { t("Accessibility Permission Granted", "辅助功能权限已授权", "アクセシビリティ権限：許可済み") }
    var accessibilityRequired: String { t("Accessibility Permission Required", "需要辅助功能权限", "アクセシビリティ権限が必要") }
    var accessibilityDesc: String { t("Required for CGEventTap button remapping and scroll handling", "用于 CGEventTap 拦截鼠标按键与滚轮事件", "ボタン割り当てやスクロール制御（CGEventTap）に必要です") }
    var inputMonitoringGranted: String { t("Input Monitoring Granted", "输入监控权限已授权", "入力監視権限：許可済み") }
    var inputMonitoringRequired: String { t("Input Monitoring Required", "需要输入监控权限", "入力監視権限が必要") }
    var inputMonitoringDesc: String { t("Required by macOS for IOHIDDeviceOpen (battery, DPI, SmartShift, gesture button)", "用于打开罗技 HID++ 硬件通道（电量、DPI、SmartShift、手势键）", "HID++ 接続（バッテリー・DPI・SmartShift・ジェスチャー）に必要です") }

    var configCardTitle: String { t("Configuration", "配置文件与迁移", "設定と移行") }
    var configCardSubtitle: String { t("All settings are stored locally as plain JSON — zero cloud, zero telemetry.", "所有设置均以明文 JSON 保存在本地，无云端同步、零遥测。", "すべての設定はローカル JSON に保存されます。クラウドやテレメトリは一切ありません。") }
    var configFileLabel: String { t("Config File", "配置文件路径", "設定ファイル") }
    var revealInFinder: String { t("Reveal in Finder", "在访达中显示", "Finder で表示") }
    var importFromMouserTitle: String { t("Import from Mouser", "从 Mouser 导入配置", "Mouser から設定をインポート") }
    var importFromMouserSubtitle: String { t("Migrate button mappings and settings from ~/Library/Application Support/Mouser/config.json", "一键迁移 ~/Library/Application Support/Mouser/config.json 中的映射与参数", "~/Library/Application Support/Mouser/config.json から設定を取り込みます") }
    var importButton: String { t("Import…", "导入…", "インポート…") }

    var diagnosticsCardTitle: String { t("Live Diagnostics", "实时硬件与内存诊断", "ライブ診断") }
    var diagnosticsCardSubtitle: String { t("Direct native IOKit HID++ 2.0 connection and real-time physical memory footprint.", "原生 IOKit HID++ 2.0 直连状态与实时物理内存占用。", "ネイティブ IOKit HID++ 2.0 接続とリアルタイム物理メモリ使用量。") }
    var metricDevice: String { t("Device", "设备型号", "デバイス") }
    var metricMemory: String { t("Physical Memory", "物理内存占用", "物理メモリ") }
    var metricTransport: String { t("Product ID / Transport", "产品 ID / 连接方式", "製品 ID / 接続") }
    var metricActiveProfile: String { t("Active Profile", "当前生效配置", "アクティブプロファイル") }
    var hidppFeaturesPrefix: String { t("HID++ Features", "已发现 HID++ 特性", "検出された HID++ 機能") }
    var refreshStats: String { t("Refresh Stats", "刷新状态", "状態を更新") }
    var reconnectMouse: String { t("Reconnect Mouse", "重连鼠标", "マウスを再接続") }
    var clearLog: String { t("Clear Log", "清空日志", "ログを消去") }
    var noActivityLogged: String { t("No activity logged yet.", "暂无事件日志。", "まだログはありません。") }

    // MARK: - Menu Bar Popover

    var profileLabel: String { t("Profile", "当前配置", "プロファイル") }
    func smartShiftToggleLabel(_ isOn: Bool) -> String {
        isOn
            ? t("SmartShift On", "SmartShift 开", "SmartShift オン")
            : t("SmartShift Off", "SmartShift 关", "SmartShift オフ")
    }
    var menuSettings: String { t("Settings…", "偏好设置…", "設定…") }
    var menuQuit: String { t("Quit Mouse", "退出 Mouse", "Mouse を終了") }

    // MARK: - Actions & Categories

    func categoryName(_ category: MouseAction.Category) -> String {
        switch category {
        case .passThrough: t("Pass-Through", "默认透传", "パススルー")
        case .navigation: t("Navigation & macOS", "桌面与系统导航", "ナビゲーション / macOS")
        case .browser: t("Browser", "浏览器", "ブラウザ")
        case .editing: t("Editing", "编辑操作", "編集")
        case .media: t("Media & Zoom", "媒体与缩放", "メディア・拡大縮小")
        case .device: t("Scroll & Device", "滚轮与硬件控制", "スクロール・デバイス")
        case .mouse: t("Mouse Buttons", "鼠标按键模拟", "マウスボタン")
        case .custom: t("Custom Shortcut", "自定义快捷键", "カスタムショートカット")
        }
    }

    func actionName(_ action: MouseAction) -> String {
        switch action {
        case .none: t("Do Nothing (Pass-through)", "不修改（默认透传）", "何もしない（パススルー）")
        case .cmdTab: t("Cmd + Tab (Switch App)", "切换应用 (Cmd+Tab)", "アプリ切替 (Cmd+Tab)")
        case .cmdShiftTab: t("Cmd + Shift + Tab (Reverse Switch)", "反向切换应用 (Cmd+Shift+Tab)", "逆順にアプリ切替 (Cmd+Shift+Tab)")
        case .missionControl: t("Mission Control", "调度中心 (Mission Control)", "Mission Control")
        case .appExpose: t("App Exposé", "应用程序窗口 (App Exposé)", "App Exposé")
        case .showDesktop: t("Show Desktop", "显示桌面", "デスクトップを表示")
        case .launchpad: t("Launchpad", "启动台 (Launchpad)", "Launchpad")
        case .spaceLeft: t("Previous Desktop (Space Left)", "切换到左侧桌面", "左のデスクトップへ移動")
        case .spaceRight: t("Next Desktop (Space Right)", "切换到右侧桌面", "右のデスクトップへ移動")
        case .pageUp: t("Page Up", "向上翻页 (Page Up)", "Page Up")
        case .pageDown: t("Page Down", "向下翻页 (Page Down)", "Page Down")
        case .home: t("Home", "行首 / 顶部 (Home)", "Home")
        case .end: t("End", "行尾 / 底部 (End)", "End")
        case .browserBack: t("Browser Back (Cmd+[)", "浏览器后退 (Cmd+[)", "ブラウザ戻る (Cmd+[)")
        case .browserForward: t("Browser Forward (Cmd+])", "浏览器前进 (Cmd+])", "ブラウザ進む (Cmd+])")
        case .closeTab: t("Close Tab (Cmd+W)", "关闭标签页 (Cmd+W)", "タブを閉じる (Cmd+W)")
        case .newTab: t("New Tab (Cmd+T)", "新建标签页 (Cmd+T)", "新しいタブ (Cmd+T)")
        case .nextTab: t("Next Tab (Cmd+Shift+])", "下一个标签页 (Cmd+Shift+])", "次のタブ (Cmd+Shift+])")
        case .prevTab: t("Previous Tab (Cmd+Shift+[)", "上一个标签页 (Cmd+Shift+[)", "前のタブ (Cmd+Shift+[)")
        case .copy: t("Copy (Cmd+C)", "复制 (Cmd+C)", "コピー (Cmd+C)")
        case .paste: t("Paste (Cmd+V)", "粘贴 (Cmd+V)", "ペースト (Cmd+V)")
        case .cut: t("Cut (Cmd+X)", "剪切 (Cmd+X)", "カット (Cmd+X)")
        case .undo: t("Undo (Cmd+Z)", "撤销 (Cmd+Z)", "取り消す (Cmd+Z)")
        case .redo: t("Redo (Cmd+Shift+Z)", "重做 (Cmd+Shift+Z)", "やり直す (Cmd+Shift+Z)")
        case .selectAll: t("Select All (Cmd+A)", "全选 (Cmd+A)", "すべて選択 (Cmd+A)")
        case .save: t("Save (Cmd+S)", "保存 (Cmd+S)", "保存 (Cmd+S)")
        case .find: t("Find (Cmd+F)", "查找 (Cmd+F)", "検索 (Cmd+F)")
        case .volumeUp: t("Volume Up", "增大音量", "音量を上げる")
        case .volumeDown: t("Volume Down", "减小音量", "音量を下げる")
        case .volumeMute: t("Volume Mute", "静音切换", "ミュート")
        case .playPause: t("Play / Pause", "播放 / 暂停", "再生 / 一時停止")
        case .nextTrack: t("Next Track", "下一曲", "次のトラック")
        case .prevTrack: t("Previous Track", "上一曲", "前のトラック")
        case .zoomIn: t("Zoom In (Cmd+=)", "放大 (Cmd+=)", "拡大 (Cmd+=)")
        case .zoomOut: t("Zoom Out (Cmd+-)", "缩小 (Cmd+-)", "縮小 (Cmd+-)")
        case .mouseLeftClick: t("Left Click", "模拟鼠标左键", "左クリック")
        case .mouseRightClick: t("Right Click", "模拟鼠标右键", "右クリック")
        case .mouseMiddleClick: t("Middle Click", "模拟鼠标中键", "中クリック")
        case .mouseBackClick: t("Back Click (Button 4)", "模拟鼠标后退键", "戻るクリック (ボタン4)")
        case .mouseForwardClick: t("Forward Click (Button 5)", "模拟鼠标前进键", "進むクリック (ボタン5)")
        case .switchScrollMode: t("Switch Scroll Mode (Ratchet / Free-Spin)", "切换滚轮模式（棘轮 / 自由）", "スクロールモード切替")
        case .toggleSmartShift: t("Toggle SmartShift", "开关 SmartShift", "SmartShift を切替")
        case .cycleDPI: t("Cycle DPI Presets", "循环切换 DPI 档位", "DPI プリセットを切替")
        case let .customShortcut(combo): t("Shortcut: \(combo)", "快捷键：\(combo)", "ショートカット: \(combo)")
        }
    }

    func shortActionName(_ action: MouseAction) -> String {
        switch action {
        case .none: t("Pass-through", "默认透传", "パススルー")
        case .missionControl: t("Mission Control", "调度中心", "Mission Control")
        case .appExpose: t("App Exposé", "应用窗口", "App Exposé")
        case .showDesktop: t("Show Desktop", "显示桌面", "デスクトップ")
        case .spaceLeft: t("Space Left", "左侧桌面", "左デスクトップ")
        case .spaceRight: t("Space Right", "右侧桌面", "右デスクトップ")
        case .browserBack: t("Browser Back", "浏览器后退", "戻る")
        case .browserForward: t("Browser Forward", "浏览器前进", "進む")
        case .switchScrollMode: t("Scroll Mode", "切换滚轮模式", "ホイール切替")
        case .copy: t("Copy", "复制", "コピー")
        case .paste: t("Paste", "粘贴", "ペースト")
        case .cmdTab: t("Cmd + Tab", "切换应用", "アプリ切替")
        case .cmdShiftTab: t("Cmd+Shift+Tab", "反向切换", "逆順切替")
        default: actionName(action)
        }
    }
}

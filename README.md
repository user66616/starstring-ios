# 星弦 StarString (iOS 17+ SwiftUI App & 手机网页版)

**星弦（StarString）** 是一款结合**轨道引力物理**与**实时音乐合成**的创意宇宙八音盒应用，内置 **周杰伦《轨迹》（A 大调 · 70 BPM）** 轨道八音盒示例与多组自由引力星系预设。

## 手机直接试玩
- **在线全屏版（iPhone Safari 直接打开，支持声音与倾斜重力）**：https://user66616.github.io/starstring-ios/
  - 在 Safari 点「分享 → 添加到主屏幕」即可像原生 App 一样全屏运行。

## 亮点功能
- **《轨迹》星轨八音盒预设**：双星沿同心轨道顺时针公转，依次拨响放射状星弦，自动衔接「副歌 A → 副歌 B → 星河间奏」，支持顶部一键跳段，且播放期间可叠加发射自由星球与星弦即兴合奏。
- **自由宇宙沙盒**：内置「银河八音盒」「双星共鸣」「流星竖琴」「空白宇宙」预设，支持轻点自动切入圆轨、拖拽弹射并实时预测引力弧线。
- **纯 Swift 实时音频合成器**：零外部音频资源文件，使用 `AVAudioEngine` + `AVAudioSourceNode` 实时多复音合成 4 种星球音色（冰晶 / 熔岩 / 脉冲 / 彗星），内置立体声延迟与大厅混响。
- **iPhone 原生体验**：支持 `CoreHaptics` 随星球速度触发细腻拨弦震动，以及 `CoreMotion` 陀螺仪倾斜手机扰动星轨引力。

## 运行方式（Mac / iPad）
1. 克隆本仓库：
   ```bash
   git clone https://github.com/user66616/starstring-ios.git
   ```
2. **Xcode (macOS)**：直接用 Xcode 打开仓库内的 `StarString.swiftpm`（或双击其中的 `Package.swift`），选择任意 iPhone 模拟器或真机，按 `Cmd + R` 即可编译运行。
3. **Swift Playgrounds (iPad / macOS)**：将 `StarString.swiftpm` 导入 Swift Playgrounds 即可直接运行。

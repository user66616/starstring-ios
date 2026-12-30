# 星弦 StarString (iOS 17+ SwiftUI App)

**星弦（StarString）** 是一款结合**轨道引力物理**与**实时音乐合成**的创意 iOS 宇宙八音盒应用。

## 核心玩法
1. **发射星球**：轻点星空自动切入稳定圆形轨道；按住并向后拖拽可实时预览引力弧线并弹射任意椭圆轨道。
2. **绘制星弦**：在宇宙中拉出发光星弦，任何星球掠过时都会物理拨动琴弦并奏响和谐音符——弦越短音高越高，弦越长音高越低。
3. **引力星核**：放置多个恒星，创造双星共鸣或 8 字形混沌轨道。
4. **4 种星球音色**：冰晶（钢片琴/钟声）、熔岩（温暖马林巴）、脉冲（深沉丝绒低音）、彗星（泛音竖琴）。
5. **4 种和谐调式**：五声星云、梦境利底亚、樱花和风、赛博暗夜——无论怎么画都动听不跑调。
6. **iPhone 硬件特性**：
   - 零外部音频文件，纯 Swift `AVAudioEngine` + `AVAudioSourceNode` 实时多复音合成 + 立体声延迟与大厅混响
   - `CoreHaptics` 随星球速度触发细腻的拨弦触感反馈
   - `CoreMotion` 陀螺仪倾斜扰动星轨引力

## 在 Mac / iPad 上运行
- **Xcode (macOS)**：直接双击打开 `StarString.swiftpm`（或 `Package.swift`），选择任意 iPhone / iPad 模拟器或真机，按 `Cmd + R` 即可运行。
- **Swift Playgrounds (iPad / macOS)**：直接将 `StarString.swiftpm` 文件夹导入 Swift Playgrounds 即可运行与体验。

# AgentStudy

面向 iOS 17.0+ / iPadOS 17.0+（适配 iPad Pro 10.5" `iPadOS 17.7` 与 iPhone 17 `iOS 26.2`）的原生 SwiftUI（Swift 6）智能体工程学习应用，采用清晰直观的学习路径、知识笔记、互动练习与间隔复习体验。

## 工程结构

- `AgentStudy/`：主应用源码与离线资源（3 个阶段、9 个课程单元共 63 节课程 JSON、28 张复习闪卡 JSON、5 套 Lottie 矢量动画 JSON、38 套 Display P3 色彩资产）
- `AgentStudyWidget/`：纯 SwiftUI 桌面小组件、锁屏组件、控制中心快捷组件与灵动岛 Live Activity 扩展（零 UIKit / 零 Lottie）
- `AgentStudy.xcodeproj/`：可直接用 Xcode 打开的工程文件（含 `Package.resolved` 与共享 Scheme）
- `project.yml`：XcodeGen 工程配置源文件

## 快速运行

1. 克隆或拉取最新代码：
   ```bash
   git pull origin main
   open AgentStudy.xcodeproj
   ```
2. 等待 Xcode 自动解析 `airbnb/lottie-spm`（`4.6.1`）依赖（如因网络未自动完成，点击菜单 `File → Packages → Resolve Package Versions`）。
3. 选中 `AgentStudy` Scheme 及目标真机/模拟器，按 `⌘R` 编译运行。

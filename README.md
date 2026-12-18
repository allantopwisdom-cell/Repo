# SwapTune 状态 1.0.0

独立的只读设置页，目标为 iOS 16.5（20F66）和 RootHide Dopamine 3.0.13-30。使用单独的包名、类名和设置入口。仅在打开或手动刷新时采样，无常驻服务、写入操作或附加特权。此分支只包含补充包，不含原插件或原始 DEB。

在已配置 PreferenceLoader 的目标环境中安装 DEB，重新打开设置，进入「SwapTune 状态」。查看实时读数、原包保存的配置、历史记录与采样时间。原包可选。文件不存在、权限不足及无法解析时保留未知。记录时间按设备本地时间显示。换出开关读数一致仅说明这一项在采样时相符。没有检测守护进程存活，也不能据此判定应用优先级或容量上限已生效。

在装有 iPhoneOS SDK 的 macOS 上执行 `bash build.sh`，运行 Foundation 测试、编译 arm64e bundle、临时签名并生成 out 目录下的 DEB 和 SHA256SUMS。libPreferences.tbd 仅声明系统 Preferences 框架的 PSViewController。构建不依赖原包文件。卸载时只移除 SwapTune Status (Read Only)。编译通过仍需在设备上核实设置页加载和读取权限。

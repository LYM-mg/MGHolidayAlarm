# 假日闹钟 · iOS 26+

[English](README.md) · 简体中文 · [繁體中文](README.zh-Hant.md)

基于 SwiftUI 与 AlarmKit 的本地优先闹钟。不使用后台保活，也不以通知铃声替代系统闹钟。

## 功能

- 支持闹钟增删改、每周作息、多地区假期和手动班休覆盖。优先级：手动覆盖 → 地区假期/调休补班 → 每周作息；多地区任一放假优先。
- **贪睡 1–60 分钟，默认 9 分钟**。旧数据自动补为 9 分钟；修改只影响后续响铃，不中断当前贪睡。
- 班休月历支持左右滑动翻月、今天高亮、手动标记及已确认系统排程圆点，可预览地区模板或某个闹钟规则。
- 离线数据涵盖 2026–2027 中国大陆（含调休）、香港公众假期、美国全国公共假日、德国及巴伐利亚州示例；设置页包含来源。
- 小、中、大号桌面组件显示下一次已确认响铃及假期倒数；贪睡阶段有锁屏和灵动岛系统实时活动。
- 支持系统解码器可读取的 MP3/FLAC/M4A/WAV；语音备忘录可存到“文件”后导入，也支持应用内最长 5 分钟录音。
- 可视化波形裁剪、双端拖柄、起点/时长控制和选区试听，最长 30 秒。采用 AVAssetExportSession 裁剪并转为 PCM CAF，不引入 FFmpeg。
- 简体中文、繁体中文、英文界面，包括组件、实时活动、错误及权限说明。用户自行输入的名称保持原文。

## 音频与共享

CAF 成品保存在 App Group 的 `Sounds` 目录，同时维护应用 `Library/Sounds` 副本：AlarmKit 命名铃声只保证从应用包或该系统支持目录查找，不能直接使用任意共享容器路径。旧铃声会惰性迁移，保留原 ID。

请只导入有权使用的音频。Apple Music 订阅与其他 DRM 音频不支持；不支持或损坏的格式会报错。音频不上传；录音进入后台或被中断时停止，取消时清理临时文件。

## 目录分组

- `MGHolidayAlarm/App`：入口、导航和生命周期。
- `Features/Alarms`、`Calendar`、`Ringtones`、`Settings`：独立功能页面。
- `Core/Alarm`：持久化、AlarmKit 排程与对账。
- `Core/Audio`：波形分析、裁剪导出与录音生命周期。
- `Shared/Models`、`Services`、`BundledData`、`Alarms`、`Widgets`：规则、离线资源与扩展协议。
- `Resources/Localization`：本地化入口与主应用字符串目录；`Resources/*.lproj`：权限说明。
- `AlarmWidget/Overview`、`LiveActivity`、`Shared`、`Resources`：桌面组件与实时活动扩展。
- `MGHolidayAlarmTests/Domain`、`Integration`：规则、迁移、翻译与真实音频导出测试。
- `MGHolidayAlarmUITests/Flows`：分别以三种语言启动，测试贪睡选择、滑动月历和音频入口。

扩展通过相对符号链接复用共享 Swift 源码及本地化入口。两端字符串目录由 `Scripts/build_localizations.py` 的同一套翻译定义生成。复制项目时须保留链接；未因整理分组重建任何已有 target。

## 构建、资源与本地化

打开 `MGHolidayAlarm.xcodeproj`，选择主应用 scheme 与 iOS 26+ 设备。应用和扩展均需 App Group `group.com.chiefsecurities.mgholidayalarm`；真机签名需要匹配团队、已注册组和 provisioning profile。录音与系统闹钟分别申请权限。

- `python3 Scripts/build_localizations.py`：重新生成已人工翻译的三语 String Catalog 与 InfoPlist 本地化资源。应用内语言控制界面及组件；iOS 控制系统权限弹窗语言与桌面名称。
- `python3 Scripts/bundle_holidays.py`：更新 `MGHolidayAlarm/Shared/BundledData/holidays.json`，发布前复核公告；香港新年度表需人工核对。
- `swift Scripts/generate_app_icon.swift`：重新生成三种外观图标。

在 Xcode 运行主应用 scheme 的测试。覆盖翻译键与格式占位符一致性、指定语言资源、旧 JSON 迁移、自定义贪睡指纹、取消和波形行为，以及真实共享 CAF/系统副本导出。UI 测试保留各语言日历截图。

## 个性化与标签发布

设置支持简体中文（默认）、繁体中文和英文；外观支持跟随系统（默认）、浅色、深色，选择会持久保存。外观设置作用于主应用，组件采用其自身的系统管理外观。

推送 `v*` 标签会触发 `.github/workflows/release.yml`：发布脚本检查（跳过 iOS 单元测试与 UI 测试）→ 签名 IPA → 上传产物 → 提交下一版本。标签须与 `Config/Version.xcconfig` 完全一致，且提交已在默认分支上。成功后补丁号和构建号各加 1，例如 `1.2.3 (42) → 1.2.4 (43)`；已打包 IPA 保留标签版本。打包失败不递增，同一发布重跑不会重复递增；不自动上传 TestFlight 或提交审核。

使用前配置仓库 Secrets：`IOS_TEAM_ID`、`IOS_CERTIFICATE_BASE64`（发行 P12）、`IOS_CERTIFICATE_PASSWORD`、`IOS_APP_PROFILE_BASE64` 和 `IOS_WIDGET_PROFILE_BASE64`（主应用和组件分别对应的 App Store Connect 描述文件，均启用共享 App Group）。Base64 值不可含换行。分支规则须允许 Actions 机器人向默认分支提交。运行器兼容性与失败恢复见[发布配置](Docs/Releasing.md)。

CI 显式加载发布版本来源 `Config/Version.xcconfig`。直接点击 Xcode 构建仍使用现有 target 版本，除非为应用和扩展绑定该基础配置并移除版本覆盖；本地命令行构建须传入 `-xcconfig Config/Version.xcconfig` 才与 CI 一致。下次打标签前先拉取自动递增提交。

## 重要限制

1. 假期规则展开为一次性系统闹钟，**不是无限期自动重复**。扫描未来 60 天，总预算 28 次，由启用闹钟均分，最多保存 8 个。请在各自排程用完前打开应用补充；后台执行及强退后的补排不保证。
2. 组件是上次确认的信息，刷新由系统决定，不能补排。时区变化、无数据年份、快照过期或排程耗尽时需打开应用。实时活动仅在贪睡阶段显示，不会提前数天常驻。
3. 不猜测缺失年份。香港公众假期不等于法定假日；美国州级差异与整个欧洲尚未覆盖。以官方公告及雇主安排为准。
4. 固定日期不会自动按旅行时区重新解释；日期、时区或夏令时变化后请打开应用同步。部分排程失败须检查并重试，开启开关不代表系统排程成功。
5. 尚无内购、年度数据自动更新、后台刷新、音量渐强或内置授权音乐；30 秒是应用裁剪策略，不是 AlarmKit 通用时长结论。
6. 模拟器测试不保证响铃可靠性或过审。必须真机验证实际响铃、自定义声音、锁屏、静音/专注、强退、重启/首次解锁、贪睡/停止、麦克风拒绝/中断及共享签名。

数据来源：[holiday-cn](https://github.com/NateScarlet/holiday-cn)、[香港政府](https://www.gov.hk/en/about/abouthk/holiday/)、[Nager.Date](https://date.nager.at/)。

首版说明已归档至 `Docs/Archive`，当前功能以本 README 及另两种语言版本为准。
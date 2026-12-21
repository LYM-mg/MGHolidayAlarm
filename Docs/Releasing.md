# Tagged release setup / 标签发布配置 / 標籤發佈設定

## 简体中文

- 先提交并推送全部源代码和 `Config/Version.xcconfig` 到仓库默认分支，再推送与 `MARKETING_VERSION` 一致的标签，如 `v1.0.0`。构建号取 `CURRENT_PROJECT_VERSION`。
- 在仓库 Settings → Secrets and variables → Actions 添加 README 列出的五个签名 Secrets。P12 必须含 Apple Distribution 私钥；主应用和组件须使用各自的 **App Store Connect 发行描述文件**。不接受开发、Ad Hoc 或企业描述文件。
- 描述文件须未过期、属于同一团队，并同时包含 `group.com.chiefsecurities.mgholidayalarm`。App ID 必须与对应 target 匹配。不要把证书、私钥或描述文件提交到 Git。
- 用 `base64 -i 文件路径 | tr -d '\n'` 取得不换行的 Base64，粘贴到对应 Secret；P12 密码单独保存为 `IOS_CERTIFICATE_PASSWORD`。
- 默认使用 `macos-26` 和运行器默认 Xcode。若工程由较新 Xcode 保存，设置仓库变量 `MACOS_RUNNER`（兼容的 macOS 运行器标签）和 `XCODE_PATH`（已安装 Xcode 的 `.app` 路径），无需模拟器。项目最低 iOS 版本不等于可打开该工程的最低 Xcode 版本。
- 工作流检查发布脚本，跳过 iOS 单元测试与 UI 测试，然后签名归档、导出 IPA、核对应用及扩展版本、上传产物。临时钥匙串和安装的描述文件在脚本退出时清理；请使用一次性运行器。IPA 与 dSYM 在 Actions 产物保留 30 天。
- 产物上传成功后，默认分支的补丁号和构建号各加 1。IPA 保留标签版本，不自动上传 TestFlight 或送审。同一版本重复执行不会重复递增；标签不要移动或复用。
- 仓库须允许 `GITHUB_TOKEN` 的 Contents 写权限，且分支规则允许机器人提交。不强推、不绕过保护规则。若签名、测试或上传失败，修正问题后重跑；若仅递增任务失败，解决权限/版本冲突后仅重跑失败任务。并发分支更新导致 push 被拒绝时，重跑会从最新分支计算。不要在自动回写完成并拉取之前发下个标签。
- `Config/Version.xcconfig` 是 **CI 发布版本来源**。CI 使用 `-xcconfig` 覆盖应用及扩展版本；直接点击 Xcode Build/Archive 尚未绑定此配置，仍使用 target 原有值。需要界面构建同步时，在 Xcode 项目配置中将其设为应用和扩展的基础配置并移除版本覆盖；或者本地命令行显式传 `-xcconfig Config/Version.xcconfig`。不会用正则修改工程内部文件。
- 本地脚本测试：`python3 -m unittest discover -s Scripts -p 'test_*.py' -v`。无签名 Secrets 或 GitHub 访问权限时，不能在本地证明云端签名发布成功。

## 繁體中文

- 先將原始碼與 `Config/Version.xcconfig` 提交至預設分支，再推送符合 `MARKETING_VERSION` 的標籤，例如 `v1.0.0`；建置號取 `CURRENT_PROJECT_VERSION`。
- 在儲存庫 Actions Secrets 設定 README 所列五項。P12 必須包含 Apple Distribution 私鑰；應用與小工具各自使用未過期、相同團隊的 **App Store Connect 發行描述檔**，並均啟用 `group.com.chiefsecurities.mgholidayalarm`。App ID 須符合 target；不接受開發、Ad Hoc 或企業描述檔。不得提交簽名材料至 Git。
- 使用 `base64 -i 檔案路徑 | tr -d '\n'` 取得不換行的 Base64。P12 密碼另存為 `IOS_CERTIFICATE_PASSWORD`。
- 預設執行器為 `macos-26`，採用預設 Xcode。必要時以變數 `MACOS_RUNNER`、`XCODE_PATH` 指定相容執行器標籤及已安裝 Xcode `.app` 路徑，不需模擬器。最低 iOS 版本不代表能開啟工程的最低 Xcode 版本。
- 封裝跳過 iOS 單元測試與 UI 測試；通過發佈指令稿檢查、簽名封存、IPA 匯出、雙 target 版本核對及產物上傳後，才向預設分支提交下一修訂號與建置號，各加 1。IPA 保留標籤版本；不自動上傳 TestFlight 或送審。重跑不會重複遞增；勿移動或重用標籤。
- 須允許 `GITHUB_TOKEN` 寫入內容及機器人提交，工作流不強推或繞過分支保護。僅回寫失敗時，修正權限／衝突後重跑失敗工作；並行更新被拒絕時從最新分支重跑。下一次標籤前，先確認回寫完成並拉取提交。
- 臨時鑰匙圈與描述檔於腳本結束時清除；請使用一次性執行器。IPA／dSYM 保留 30 天。
- `Config/Version.xcconfig` 是 **CI 發佈版本來源**。直接點擊 Xcode Build/Archive 仍使用既有 target 值；若需同步，設定應用及擴充的基礎設定並移除版本覆寫，或於命令列傳入 `-xcconfig Config/Version.xcconfig`。不直接修改工程內部格式。
- 本機腳本測試：`python3 -m unittest discover -s Scripts -p 'test_*.py' -v`。缺少 Secrets 或 GitHub 權限時，無法在本機驗證雲端簽名發佈。

## English

1. Commit and push source and `Config/Version.xcconfig` to the default branch. Push an immutable tag exactly matching `vMARKETING_VERSION`, such as `v1.0.0`; the build is `CURRENT_PROJECT_VERSION`.
2. Set the five repository Actions secrets documented in the README. Export an Apple Distribution P12 **with its private key**, plus separate, unexpired App Store Connect distribution profiles for app and widget. Both profiles must match the team and registered App Group; their explicit App IDs must match their targets. Development, Ad Hoc and enterprise profiles are rejected. Never commit signing material.
3. Generate single-line Base64 with `base64 -i path/to/file | tr -d '\n'`; store the P12 password separately in `IOS_CERTIFICATE_PASSWORD`.
4. The default runner is `macos-26` with its default Xcode. Optional repository variables `MACOS_RUNNER` and `XCODE_PATH` select a compatible runner label and installed Xcode `.app` path. Packaging does not require a simulator. An iOS deployment target does not imply that older Xcode versions can read a project saved by newer Xcode.
5. Packaging skips iOS unit and UI tests. Release script checks, archive, signed IPA export, version checks for both targets and artifact upload must succeed before the next patch/build commit. The IPA retains the tagged version; no TestFlight upload or review submission occurs. Retries are idempotent. Do not move or reuse tags.
6. Permit the Actions bot to commit with `GITHUB_TOKEN` Contents write permission under branch rules. No force-push or protection bypass is used. If only write-back failed, resolve permissions/version conflicts and rerun that failed job. A rejected concurrent push can be rerun against the latest branch. Pull the version commit before the next tag.
7. Temporary keychain/profiles are removed on script exit; use disposable runners. IPA/dSYMs are retained for 30 days.
8. The xcconfig is the **CI release** version source. Direct Xcode GUI builds still use existing target values unless the file is configured as the app/widget base configuration and version overrides are removed. Pass `-xcconfig Config/Version.xcconfig` for matching local CLI builds. Internal project files are not rewritten.
9. Run script checks with `python3 -m unittest discover -s Scripts -p 'test_*.py' -v`. Real cloud signing cannot be verified locally without the repository credentials and signing Secrets.
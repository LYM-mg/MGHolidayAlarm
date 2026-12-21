# Tagged release setup / 标签发布配置 / 標籤發佈設定

## 简体中文

未签名打包不需要 Apple Developer 账号、证书、描述文件或签名 Secrets。IPA 不能直接安装到普通 iPhone，也不能提交 TestFlight 或 App Store。

- 先提交并推送全部源代码和 `Config/Version.xcconfig` 到仓库默认分支，再推送与 `MARKETING_VERSION` 一致的标签，如 `v1.0.0`。构建号取 `CURRENT_PROJECT_VERSION`。
- 默认使用 `macos-26` 和运行器默认 Xcode。若工程由较新 Xcode 保存，设置仓库变量 `MACOS_RUNNER`（兼容的 macOS 运行器标签）和 `XCODE_PATH`（已安装 Xcode 的 `.app` 路径），无需模拟器。项目最低 iOS 版本不等于可打开该工程的最低 Xcode 版本。
- 工作流检查发布脚本，跳过 iOS 单元测试与 UI 测试，然后无签名归档并封装 IPA、核对应用及扩展版本、上传产物。IPA 与 dSYM 在 Actions 产物保留 30 天。
- 产物上传并将未签名 IPA 附加到对应 GitHub Release 后，默认分支的补丁号和构建号各加 1。IPA 保留标签版本，不自动上传 TestFlight 或送审。同一版本重复执行不会重复递增；标签不要移动或复用。
- 仓库须允许 `GITHUB_TOKEN` 的 Contents 写权限，且分支规则允许机器人提交。不强推、不绕过保护规则。若检查、归档或上传失败，修正问题后重跑；若仅递增任务失败，解决权限/版本冲突后仅重跑失败任务。并发分支更新导致 push 被拒绝时，重跑会从最新分支计算。不要在自动回写完成并拉取之前发下个标签。
- `Config/Version.xcconfig` 是 **CI 发布版本来源**。CI 使用 `-xcconfig` 覆盖应用及扩展版本；直接点击 Xcode Build/Archive 尚未绑定此配置，仍使用 target 原有值。需要界面构建同步时，在 Xcode 项目配置中将其设为应用和扩展的基础配置并移除版本覆盖；或者本地命令行显式传 `-xcconfig Config/Version.xcconfig`。不会用正则修改工程内部文件。
- 本地脚本测试：`python3 -m unittest discover -s Scripts -p 'test_*.py' -v`。本机可用 `RELEASE_TAG=v1.0.0 bash Scripts/archive_unsigned.sh` 验证打包（替换为当前版本）。

## 繁體中文

未簽名封裝不需要 Apple Developer 帳號、憑證、描述檔或簽名 Secrets。IPA 無法直接安裝到一般 iPhone，也無法提交 TestFlight 或 App Store。

- 先將原始碼與 `Config/Version.xcconfig` 提交至預設分支，再推送符合 `MARKETING_VERSION` 的標籤，例如 `v1.0.0`；建置號取 `CURRENT_PROJECT_VERSION`。
- 預設執行器為 `macos-26`，採用預設 Xcode。必要時以變數 `MACOS_RUNNER`、`XCODE_PATH` 指定相容執行器標籤及已安裝 Xcode `.app` 路徑，不需模擬器。最低 iOS 版本不代表能開啟工程的最低 Xcode 版本。
- 封裝跳過 iOS 單元測試與 UI 測試；通過發佈指令稿檢查、未簽名封存、IPA 封裝、雙 target 版本核對、產物上傳及 GitHub Release 發佈後，才向預設分支提交下一修訂號與建置號，各加 1。IPA 保留標籤版本；不自動上傳 TestFlight 或送審。重跑不會重複遞增；勿移動或重用標籤。
- 須允許 `GITHUB_TOKEN` 寫入內容及機器人提交，工作流不強推或繞過分支保護。僅回寫失敗時，修正權限／衝突後重跑失敗工作；並行更新被拒絕時從最新分支重跑。下一次標籤前，先確認回寫完成並拉取提交。
- `Config/Version.xcconfig` 是 **CI 發佈版本來源**。直接點擊 Xcode Build/Archive 仍使用既有 target 值；若需同步，設定應用及擴充的基礎設定並移除版本覆寫，或於命令列傳入 `-xcconfig Config/Version.xcconfig`。不直接修改工程內部格式。
- 本機腳本測試：`python3 -m unittest discover -s Scripts -p 'test_*.py' -v`。本機可執行 `RELEASE_TAG=v1.0.0 bash Scripts/archive_unsigned.sh` 驗證封裝（替換為目前版本）。

## English

Unsigned packaging requires no Apple Developer account, certificate, provisioning profile or signing secret. The IPA cannot be installed directly on a standard iPhone or submitted to TestFlight or the App Store.

1. Commit and push source and `Config/Version.xcconfig` to the default branch. Push an immutable tag exactly matching `vMARKETING_VERSION`, such as `v1.0.0`; the build is `CURRENT_PROJECT_VERSION`.
2. The default runner is `macos-26` with its default Xcode. Optional repository variables `MACOS_RUNNER` and `XCODE_PATH` select a compatible runner label and installed Xcode `.app` path. Packaging does not require a simulator. An iOS deployment target does not imply that older Xcode versions can read a project saved by newer Xcode.
3. Packaging skips iOS unit and UI tests. Release script checks, unsigned archive, IPA packaging, version checks for both targets, artifact upload, and publication to GitHub Releases must succeed before the next patch/build commit. The IPA retains the tagged version; no TestFlight upload or review submission occurs. Retries are idempotent. Do not move or reuse tags.
4. Permit the Actions bot to commit with `GITHUB_TOKEN` Contents write permission under branch rules. No force-push or protection bypass is used. If only write-back failed, resolve permissions/version conflicts and rerun that failed job. A rejected concurrent push can be rerun against the latest branch. Pull the version commit before the next tag.
5. The xcconfig is the **CI release** version source. Direct Xcode GUI builds still use existing target values unless the file is configured as the app/widget base configuration and version overrides are removed. Pass `-xcconfig Config/Version.xcconfig` for matching local CLI builds. Internal project files are not rewritten.
6. Run script checks with `python3 -m unittest discover -s Scripts -p 'test_*.py' -v`. To verify packaging locally, run `RELEASE_TAG=v1.0.0 bash Scripts/archive_unsigned.sh` with the current version substituted.

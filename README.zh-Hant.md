# 假日鬧鐘 · iOS 26+

[English](README.md) · [简体中文](README.zh-Hans.md) · 繁體中文

以 SwiftUI 與 AlarmKit 建立的本機優先鬧鐘。不維持應用背景執行，也不以通知鈴聲代替系統鬧鐘。

## 功能

- 支援新增、編輯、刪除鬧鐘、每週作息、多地區假期及手動班休覆寫。優先順序：手動覆寫 → 地區假期／調休補班 → 每週作息；多地區任一放假優先。
- **貪睡 1–60 分鐘，預設 9 分鐘**。舊資料自動補為 9 分鐘；修改僅影響後續響鈴，不中斷目前貪睡。
- 班休日曆支援左右滑動切換月份、今天高亮、手動標記及已確認系統排程圓點，可預覽地區範本或某個鬧鐘規則。
- 離線資料涵蓋 2026–2027 中國大陸（含調休）、香港公眾假期、美國全國公眾假期、德國及巴伐利亞州範例；設定頁包含來源。
- 小、中、大尺寸主畫面小工具顯示下次已確認響鈴及假期倒數；貪睡階段提供鎖定畫面及動態島系統即時動態。
- 支援系統解碼器可讀取的 MP3/FLAC/M4A/WAV；語音備忘錄可儲存至「檔案」後匯入，也支援應用內最長 5 分鐘錄音。
- 視覺化波形裁剪、兩端拖曳、起點／時長控制及選區試聽，最長 30 秒。採用 AVAssetExportSession 裁剪並轉為 PCM CAF，不引入 FFmpeg。
- 簡體中文、繁體中文、英文介面，包含小工具、即時動態、錯誤及權限說明。使用者自行輸入的名稱保持原文。

## 音訊與共享

CAF 成品儲存在 App Group 的 `Sounds` 目錄，同時維護應用 `Library/Sounds` 副本：AlarmKit 命名鈴聲僅保證從應用套件或該系統支援目錄尋找，不能直接使用任意共享容器路徑。舊鈴聲會延後遷移，保留原 ID。

請只匯入有權使用的音訊。Apple Music 訂閱及其他 DRM 音訊不支援；不支援或損壞的格式會報錯。音訊不上傳；錄音進入背景或遭中斷時停止，取消時清理暫存檔。

## 目錄分組

- `MGHolidayAlarm/App`：入口、導覽及生命週期。
- `Features/Alarms`、`Calendar`、`Ringtones`、`Settings`：獨立功能頁面。
- `Core/Alarm`：持久化、AlarmKit 排程與核對。
- `Core/Audio`：波形分析、裁剪匯出及錄音生命週期。
- `Shared/Models`、`Services`、`BundledData`、`Alarms`、`Widgets`：規則、離線資源及擴充協定。
- `Resources/Localization`：本地化入口與主應用字串目錄；`Resources/*.lproj`：權限說明。
- `AlarmWidget/Overview`、`LiveActivity`、`Shared`、`Resources`：主畫面小工具與即時動態擴充。
- `MGHolidayAlarmTests/Domain`、`Integration`：規則、遷移、翻譯及實際音訊匯出測試。
- `MGHolidayAlarmUITests/Flows`：分別以三種語言啟動，測試貪睡選擇、滑動月曆及音訊入口。

擴充透過相對符號連結重用共享 Swift 原始碼及本地化入口。兩端字串目錄由 `Scripts/build_localizations.py` 的同一組翻譯定義產生。複製專案時須保留連結；未因整理分組重建任何既有 target。

## 建置、資源與本地化

開啟 `MGHolidayAlarm.xcodeproj`，選擇主應用 scheme 與 iOS 26+ 裝置。應用及擴充均須使用 App Group `group.com.chiefsecurities.mgholidayalarm`；實機簽名需要相符團隊、已註冊群組及 provisioning profile。錄音與系統鬧鐘分別申請權限。

- `python3 Scripts/build_localizations.py`：重新產生已人工翻譯的三語 String Catalog 與 InfoPlist 本地化資源。應用內語言控制介面及小工具；iOS 控制系統權限提示語言與主畫面名稱。
- `python3 Scripts/bundle_holidays.py`：更新 `MGHolidayAlarm/Shared/BundledData/holidays.json`，發佈前複核公告；香港新年度表須人工核對。
- `swift Scripts/generate_app_icon.swift`：重新產生三種外觀圖示。

在 Xcode 執行主應用 scheme 的測試。涵蓋翻譯鍵與格式佔位符一致性、指定語言資源、舊 JSON 遷移、自訂貪睡指紋、取消及波形行為，以及實際共享 CAF／系統副本匯出。UI 測試保留各語言月曆截圖。

## 個人化與標籤發佈

設定支援簡體中文（預設）、繁體中文和英文；外觀支援跟隨系統（預設）、淺色、深色，選擇會持續儲存。外觀設定作用於主應用，小工具採用其自身的系統管理外觀。

推送 `v*` 標籤會觸發 `.github/workflows/release.yml`：發佈指令稿檢查（跳過 iOS 單元測試與 UI 測試）→ 簽名 IPA → 上傳產物 → 提交下一版本。標籤須與 `Config/Version.xcconfig` 完全一致，且提交已在預設分支上。成功後修訂號與建置號各加 1，例如 `1.2.3 (42) → 1.2.4 (43)`；已封裝 IPA 保留標籤版本。封裝失敗不遞增，同一發佈重跑不會重複遞增；不自動上傳 TestFlight 或送審。

使用前設定儲存庫 Secrets：`IOS_TEAM_ID`、`IOS_CERTIFICATE_BASE64`（發行 P12）、`IOS_CERTIFICATE_PASSWORD`、`IOS_APP_PROFILE_BASE64` 和 `IOS_WIDGET_PROFILE_BASE64`（主應用與小工具分別對應的 App Store Connect 描述檔，均啟用共享 App Group）。Base64 值不可含換行。分支規則須允許 Actions 機器人向預設分支提交。執行器相容性及失敗復原見[發佈設定](Docs/Releasing.md)。

CI 明確載入發佈版本來源 `Config/Version.xcconfig`。直接點擊 Xcode 建置仍使用既有 target 版本，除非為應用及擴充綁定該基礎設定並移除版本覆寫；本機命令列建置須傳入 `-xcconfig Config/Version.xcconfig` 才與 CI 一致。下次加標籤前先拉取自動遞增提交。

## 重要限制

1. 假期規則展開為一次性系統鬧鐘，**不是無限期自動重複**。掃描未來 60 天，總預算 28 次，由啟用鬧鐘均分，最多儲存 8 個。請在各自排程用完前開啟應用補充；背景執行及強制結束後的補排不保證。
2. 小工具是上次確認的資訊，更新由系統決定，不能補排。時區變更、無資料年份、快照過期或排程用盡時須開啟應用。即時動態僅於貪睡階段顯示，不會提前數天常駐。
3. 不猜測缺失年份。香港公眾假期不等於法定假日；美國州級差異及整個歐洲尚未涵蓋。以官方公告及僱主安排為準。
4. 固定日期不會自動依旅行時區重新解讀；日期、時區或日光節約時間變更後請開啟應用同步。部分排程失敗須檢查並重試，啟用開關不代表系統排程成功。
5. 尚無內購、年度資料自動更新、背景更新、音量漸強或內建授權音樂；30 秒是應用裁剪策略，不是 AlarmKit 通用時長結論。
6. 模擬器測試不保證響鈴可靠性或審核通過。必須實機驗證響鈴、自訂聲音、鎖定畫面、靜音／專注、強制結束、重新啟動／首次解鎖、貪睡／停止、麥克風拒絕／中斷及共享簽名。

資料來源：[holiday-cn](https://github.com/NateScarlet/holiday-cn)、[香港政府](https://www.gov.hk/en/about/abouthk/holiday/)、[Nager.Date](https://date.nager.at/)。

首版說明已封存至 `Docs/Archive`，目前功能以本 README 及另兩種語言版本為準。
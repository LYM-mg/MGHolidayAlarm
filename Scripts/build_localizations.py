"""Generate manually reviewed Simplified/Traditional Chinese and English catalogs."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ROWS = """
版本体验|版本體驗|Edition preview
Pro 体验|Pro 體驗|Preview Pro
当前：Pro 版|目前：Pro 版|Current: Pro
当前：免费版|目前：免費版|Current: Free
仅用于本机体验，不收费。切换版本不会删除数据或取消现有闹钟。|僅供本機體驗，不收費。切換版本不會刪除資料或取消現有鬧鐘。|Local preview only. No charge. Switching editions does not delete data or cancel existing alarms.
免费版支持 2 个闹钟、单地区假期和 1 个自定义铃声。Pro 支持 8 个闹钟、多地区、轮班与模板、批量放假和分日铃声。|免費版支援 2 個鬧鐘、單地區假期和 1 個自訂鈴聲。Pro 支援 8 個鬧鐘、多地區、輪班與範本、批次放假和分日鈴聲。|Free supports two alarms, one holiday region per alarm, and one custom sound. Pro supports eight alarms, multiple regions, shift cycles and templates, multi-alarm vacations, and sounds by day type.
免费版放假计划只能选择一个闹钟。|免費版放假計畫只能選擇一個鬧鐘。|Free vacation plans can pause only one alarm.
创建或修改作息模板需要 Pro。|建立或修改作息範本需要 Pro。|Creating or editing work templates requires Pro.
多地区、大小周、轮班、共享模板和分日铃声需要 Pro。|多地區、大小週、輪班、共享範本和分日鈴聲需要 Pro。|Multiple regions, alternating Saturdays, shift cycles, shared templates, and sounds by day type require Pro.
免费版最多添加一个自定义铃声。|免費版最多新增一個自訂鈴聲。|Free supports one custom sound.
设置新增免费版与 Pro 体验切换，不收费且保留现有数据。|設定新增免費版與 Pro 體驗切換，不收費且保留現有資料。|Switch between Free and Pro previews in Settings, without payment or loss of existing data.
免费版最多新建 2 个闹钟，Pro 体验最多 8 个，并显示皇冠徽章。|免費版最多新增 2 個鬧鐘，Pro 體驗最多 8 個，並顯示皇冠徽章。|Free users can create up to 2 alarms. Pro Preview raises the limit to 8 and displays a crown badge.
改进系统排程恢复：重启后可核对登记记录并重试取消。|改善系統排程復原：重新開啟應用程式後可核對登記記錄並重試取消。|Improved schedule recovery: reopening the app checks system registrations and retries pending cancellations.
首页显示首个未登记日期及原因，并可直接重新同步。|首頁顯示首個未登記日期及原因，並可直接重新同步。|The alarm list shows the first missing reminder, explains why, and offers a resync button.
保存和手动同步时显示居中加载指示器，设置页同步后显示结果。|儲存和手動同步時顯示置中的進度指示器，設定頁同步後顯示結果。|Saving and manual sync show a centered progress indicator. Settings shows the sync result when it finishes.
暂无预计响铃|暫無預計響鈴|No expected alarm
旧提醒未能取消|舊提醒未能取消|Could not cancel the previous reminder
系统取消尚未确认，原提醒仍可能响铃。|系統取消尚未確認，原提醒仍可能響鈴。|Cancellation is not confirmed. Previous alarms may still ring.
超出本次预排预算|超出本次預排預算|Outside the scheduling budget
180 天和 360 次是应用预排预算，不是系统保证。请定期打开应用补排。|180 天和 360 次是應用程式的預排預算，不是系統保證。請定期開啟應用程式補排。|180 days and 360 reminders are app scheduling limits, not system guarantees. Open the app regularly to replenish reminders.
系统容量已满|系統容量已滿|System capacity reached
闹钟列表显示下一次已登记提醒和最近的排程缺口。|鬧鐘列表顯示下一次已登記提醒和最近的排程缺口。|The alarm list shows the next registered reminder and the nearest schedule gap.
同步保留未变更的提醒，并报告部分失败。|同步保留未變更的提醒，並回報部分失敗。|Sync preserves unchanged reminders and reports partial failures.
保存放假计划或作息模板前可查看排程影响。|儲存放假計畫或作息範本前可查看排程影響。|Preview schedule changes before saving a vacation or work template.
放假模式：按日期范围暂停指定闹钟，结束后恢复原有规则。|放假模式：依日期範圍暫停指定鬧鐘，結束後恢復原有規則。|Vacation mode pauses selected alarms for a date range and resumes their normal rules afterward.
日历显示响铃或跳过原因；闹钟列表显示各自最后一条已核验的排程。|日曆顯示響鈴或略過原因；鬧鐘列表顯示各自最後一筆已核驗的排程。|The calendar explains why alarms ring or are skipped, and the alarm list shows each alarm’s last verified schedule entry.
多个闹钟可共用作息模板，支持双休、大小周、地区假期、手动覆盖及自定义轮班周期。|多個鬧鐘可共用作息範本，支援雙休、大小週、地區假期、手動覆寫及自訂輪班週期。|Share work templates across alarms, with weekends off, alternating Saturdays, regional holidays, manual overrides, and custom shift cycles.
可分别设置常规、补班日和休息日铃声；休息日响铃默认关闭。|可分別設定一般、補班日和休息日鈴聲；休息日響鈴預設關閉。|Set separate sounds for regular, make-up work, and rest days. Rest-day alarms are off by default.
作息模板|作息範本|Work templates
独立作息|獨立作息|Independent schedule
新建模板|新增範本|New template
模板名称|範本名稱|Template name
轮班周期|輪班週期|Shift cycle
周期首个工作日|週期首個工作日|First working day of cycle
轮班休息日|輪班休息日|Shift rest day
补班日铃声|補班日鈴聲|Make-up workday sound
休息日铃声|休息日鈴聲|Rest day sound
休息日也响铃|休息日也響鈴|Ring on rest days too
沿用闹钟铃声|沿用鬧鐘鈴聲|Use the main alarm sound
缺少假期数据，未排程|缺少假期資料，未排程|Not scheduled: holiday data unavailable
无该年度假期安排|無該年度假期安排|No holiday schedule for this year
缺少年度假期安排时，日历仍显示中国大陆、香港、美国、德国及巴伐利亚州的常见节日名称。|缺少年度假期安排時，日曆仍顯示中國大陸、香港、美國、德國及巴伐利亞州的常見節日名稱。|When annual holiday schedules are unavailable, the calendar still shows common holiday names for mainland China, Hong Kong, the US, Germany, and Bavaria.
月历只提示一次缺少年度假期安排；应响但未登记的提醒单独标为未排程。|月曆只提示一次缺少年度假期安排；應響但未登記的提醒單獨標為未排程。|The month view shows a single notice for missing annual holiday data and separately labels unregistered reminders as not scheduled.
节日名称仅供显示，不推断连休、补假或补班，也不改变闹钟排程。|節日名稱僅供顯示，不推斷連休、補假或補班，也不改變鬧鐘排程。|Holiday names are display only. They do not infer multi-day breaks, substitute holidays, or makeup workdays, and do not change alarm schedules.
未排程|未排程|Not scheduled
不是一次性闹钟的响铃日期|不是一次性鬧鐘的響鈴日期|Not the one-time alarm date
时间已过，无响铃记录|時間已過，無響鈴記錄|Time passed; no ringing history is available
按规则应响，但系统尚未登记|依規則應響，但系統尚未登記|Expected to ring, but not registered with the system
按规则应响，但系统排程尚未核验|依規則應響，但系統排程尚未核驗|Expected to ring, but the system schedule is unverified
暂无已登记提醒|暫無已登記提醒|No registered reminders
系统排程尚未核验|系統排程尚未核驗|System schedule unverified
放假模式|放假模式|Vacation mode
开始日期|開始日期|Start date
结束日期|結束日期|End date
选择暂停的闹钟|選擇暫停的鬧鐘|Choose alarms to pause
取消放假计划|取消放假計畫|Remove vacation plan
尚未登记假期后的提醒|尚未登記假期後的提醒|No alarm registered after vacation
起止日期均包含在内。假期结束后按原规则恢复；未登记的提醒仍需打开应用补排。已响铃或贪睡的闹钟不受影响。|起止日期均包含在內。假期結束後依原規則恢復；未登記的提醒仍需開啟應用補排。已響鈴或貪睡的鬧鐘不受影響。|Both dates are inclusive. Your normal rules resume afterward. Reopen the app to schedule unregistered reminders. Alarms already ringing or snoozing are unaffected.
删除铃声？使用它的闹钟将改用系统默认。|刪除鈴聲？使用它的鬧鐘將改用系統預設。|Delete this sound? Alarms using it will switch to the system default.
已达到系统闹钟容量，部分日期尚未排程。|已達到系統鬧鐘容量，部分日期尚未排程。|The system alarm limit was reached. Some dates are not scheduled yet.
未选择重复日|未選擇重複日|No repeat days selected
节气来源：香港天文台（2020–2030）|節氣來源：香港天文台（2020–2030）|Solar terms: Hong Kong Observatory (2020–2030)
尚未内置|尚未內建|Not bundled yet
排序|排序|Reorder
暂停|暫停|Pause
帮助与关于|說明與關於|Help & About
帮助|說明|Help
反馈|意見回饋|Feedback
关于假日闹钟|關於假日鬧鐘|About Holiday Alarm
检查更新|檢查更新|Check for updates
去评分|前往評分|Rate the app
功能介绍|功能介紹|Version history
条款与规则|條款與規則|Terms & guidelines
反馈内容|意見內容|Message
打开邮件草稿|開啟郵件草稿|Open email draft
无法打开邮件应用|無法開啟郵件 App|Unable to open a mail app
已发布|已發佈|Released
开发中|開發中|In development
新建闹钟后选择时间与重复方式，再允许系统闹钟权限。|新增鬧鐘後選擇時間與重複方式，再允許系統鬧鐘權限。|Create an alarm, choose its time and repeat mode, then grant system alarm access.
在日历中查看休假、补班与已登记的系统排程。|在日曆中查看休假、補班與已登記的系統排程。|Use the calendar to see holidays, make-up workdays, and registered system alarms.
闹钟依赖系统权限与设备设置；重要事项请使用备用提醒。假期数据仅供参考。只导入有权使用的音频。录音和铃声保存在本机；仅在你主动发送邮件时，反馈内容才会离开应用。|鬧鐘仰賴系統權限與裝置設定；重要事項請使用備用提醒。假期資料僅供參考。只匯入有權使用的音訊。錄音和鈴聲儲存在本機；僅在你主動傳送郵件時，意見內容才會離開應用程式。|Alarms depend on system permissions and device settings; use a backup reminder for important events. Holiday data is for reference only. Import only audio you have the right to use. Recordings and sounds stay on your device. Feedback leaves the app only when you choose to send an email.
一次性闹钟、大小周、排程优化与同步反馈。|一次性鬧鐘、大小週、排程最佳化與同步提示。|One-time alarms, alternate Saturdays, improved scheduling, and sync feedback.
农历月历、角标与快速日期跳转。|農曆月曆、角標與快速日期跳轉。|Lunar calendar, day badges, and quick date navigation.
自定义铃声排序及浮动试听控制。|自訂鈴聲排序及浮動試聽控制。|Custom sound reordering and floating preview controls.
帮助、邮件反馈、评分与版本记录。|說明、郵件意見回饋、評分與版本記錄。|Help, email feedback, ratings, and version history.
AlarmKit 假期闹钟、自定义贪睡与离线地区日历。|AlarmKit 假期鬧鐘、自訂貪睡與離線地區日曆。|AlarmKit holiday alarms, configurable snooze, and offline regional calendars.
铃声导入、录音、波形裁剪与试听。|鈴聲匯入、錄音、波形裁剪與試聽。|Sound importing, recording, waveform trimming, and previews.
桌面组件、灵动岛，以及三语与主题设置。|主畫面小工具、動態島，以及三語與主題設定。|Home Screen widgets, Dynamic Island, three languages, and appearance settings.
小寒|小寒|Minor Cold
大寒|大寒|Major Cold
立春|立春|Beginning of Spring
雨水|雨水|Rain Water
惊蛰|驚蟄|Awakening of Insects
春分|春分|Spring Equinox
清明|清明|Clear and Bright
谷雨|穀雨|Grain Rain
立夏|立夏|Beginning of Summer
小满|小滿|Grain Buds
芒种|芒種|Grain in Ear
夏至|夏至|Summer Solstice
小暑|小暑|Minor Heat
大暑|大暑|Major Heat
立秋|立秋|Beginning of Autumn
处暑|處暑|End of Heat
白露|白露|White Dew
秋分|秋分|Autumn Equinox
寒露|寒露|Cold Dew
霜降|霜降|Frost Descent
立冬|立冬|Beginning of Winter
小雪|小雪|Minor Snow
大雪|大雪|Major Snow
冬至|冬至|Winter Solstice
一次性|一次性|One-time
重复|重複|Repeating
重复方式|重複方式|Repeat mode
响铃日期|響鈴日期|Alarm date
选择补班周内的一天|選擇補班週內的一天|Select a date in a working Saturday week
大小周|大小週|Alternate Saturdays
工作日|工作日|Weekdays
同步完成|同步完成|Sync complete
确定|確定|Done
暂无可排程日期，请检查响铃时间、作息和假期数据。|暫無可排程日期，請檢查響鈴時間、作息和假期資料。|No upcoming alarms. Check the alarm date, work schedule, and holiday data.
重复闹钟预排未来 180 天，全应用最多 360 次，优先保留每个闹钟的下一次响铃。请定期打开应用补充。|重複鬧鐘預排未來 180 天，全應用最多 360 次，優先保留每個鬧鐘的下一次響鈴。請定期開啟應用補充。|Repeating alarms are planned up to 180 days ahead, with up to 360 occurrences across the app. Each alarm's next occurrence takes priority. Open the app regularly to refill the schedule.
个性化|個人化|Personalization
语言|語言|Language
外观主题|外觀主題|Appearance
跟随系统|跟隨系統|System
浅色|淺色|Light
深色|深色|Dark
简体中文|简体中文|简体中文
繁體中文|繁體中文|繁體中文
English|English|English
语言应用于界面和组件；系统权限提示与桌面名称由 iOS 语言设置决定。|語言套用於介面與小工具；系統權限提示與主畫面名稱由 iOS 語言設定決定。|Applies to the interface and widgets. System permission prompts and the Home Screen name follow the iOS app language setting.
闹钟|鬧鐘|Alarms
日历|日曆|Calendar
铃声|鈴聲|Sounds
设置|設定|Settings
假日闹钟|假日鬧鐘|Holiday Alarm
假日清晨|假日清晨|Holiday Morning
需要注意|請注意|Attention
知道了|知道了|OK
保存|儲存|Save
取消|取消|Cancel
删除|刪除|Delete
导出|匯出|Export
停止|停止|Stop
继续|繼續|Resume
今天|今天|Today
上个月|上個月|Previous month
下个月|下個月|Next month
让假期，自然醒|讓假期，自然醒|Sleep in on holidays
把安心留给清晨|把安心留給清晨|Wake up with peace of mind
暂无已确认的系统排程|暫無已確認的系統排程|No confirmed system alarms
保存并开启闹钟时，将申请系统闹钟权限|儲存並開啟鬧鐘時，將申請系統鬧鐘權限|Save and enable an alarm to request system permission.
我的闹钟|我的鬧鐘|My alarms
还没有闹钟|還沒有鬧鐘|No alarms yet
点右上角 +，设置属于你的工作日清晨|點右上角 +，設定屬於你的工作日清晨|Tap + to create your weekday wake-up.
智能跳过假期 · 含补班|智慧略過假期 · 含補班|Skip holidays · include make-up workdays
按每周作息响铃|依每週作息響鈴|Follow weekly schedule
启用闹钟|啟用鬧鐘|Enable alarm
已关闭|已關閉|Off
离线规则 · 系统级提醒|離線規則 · 系統級提醒|Offline rules · system alarms
最多预排未来 60 天内的 28 次提醒，由已开启闹钟均分。请在排程用完前打开应用补充；未覆盖年份不会自动排程。|最多預排未來 60 天內的 28 次提醒，由已開啟鬧鐘均分。請在排程用完前開啟應用補充；未涵蓋年份不會自動排程。|Up to 28 occurrences within 60 days, shared across enabled alarms. Open the app before each queue runs out. Years without holiday data are not scheduled.
重新同步系统闹钟|重新同步系統鬧鐘|Sync system alarms
新建闹钟|新增鬧鐘|Add alarm
早起通勤|早起通勤|Morning commute
响铃时间|響鈴時間|Alarm time
闹钟名称|鬧鐘名稱|Alarm name
开启闹钟|開啟鬧鐘|Alarm enabled
每周作息|每週作息|Weekly schedule
节假日不响，补班日响|假期不響，補班日響|Skip holidays, include make-up workdays
假期规则|假期規則|Holiday rules
多地区：任一地区放假则休息。手动日期覆盖优先于假期。时间与日期均以设备当前时区解释，旅行后请打开应用重新同步。|多地區：任一地區放假則休息。手動日期覆寫優先於假期。時間與日期均以裝置目前時區解讀，旅行後請開啟應用重新同步。|With multiple regions, any holiday takes priority. Manual overrides take precedence. Dates and times use the device time zone. Open the app to resync after travel.
贪睡|貪睡|Snooze
贪睡时长|貪睡時長|Snooze duration
贪睡分钟数|貪睡分鐘數|Snooze minutes
默认 9 分钟。修改只影响后续响铃，不中断当前贪睡。|預設 9 分鐘。修改只影響後續響鈴，不中斷目前貪睡。|Defaults to 9 minutes. Changes apply to future alarms, not an active snooze.
闹钟铃声|鬧鐘鈴聲|Alarm sound
系统默认|系統預設|System default
可先到铃声库导入音乐或录音。贪睡倒计时支持锁屏与灵动岛展示。|可先到鈴聲庫匯入音樂或錄音。貪睡倒數支援鎖定畫面與動態島。|Import music or a recording in Sounds. Snooze countdowns support the Lock Screen and Dynamic Island.
未来响铃 · 规则预览，保存后才排程|未來響鈴 · 規則預覽，儲存後才排程|Preview · scheduled only after saving
未来 60 天内无可排程日期，请检查作息与数据覆盖年份。|未來 60 天內無可排程日期，請檢查作息與資料涵蓋年份。|No eligible dates within 60 days. Check the schedule and holiday coverage.
编辑闹钟|編輯鬧鐘|Edit alarm
你的音乐，你的清晨|你的音樂，你的清晨|Your music. Your morning.
导入 MP3、FLAC、M4A 或 WAV，也可从语音备忘录存到文件后导入。只使用你有权使用的音频。|匯入 MP3、FLAC、M4A 或 WAV，也可從語音備忘錄儲存至檔案後匯入。只使用你有權使用的音訊。|Import MP3, FLAC, M4A or WAV, including Voice Memos saved to Files. Only use audio you have the right to use.
从文件导入音频|從檔案匯入音訊|Import from Files
录制新铃声|錄製新鈴聲|Record a sound
可用铃声|可用鈴聲|Available sounds
试听|試聽|Preview
停止试听|停止試聽|Stop preview
铃声库|鈴聲庫|Sound library
铃声名称|鈴聲名稱|Sound name
拖动两端选择片段，或移动起点寻找副歌。最长 30 秒。|拖動兩端選擇片段，或移動起點尋找副歌。最長 30 秒。|Drag the handles to select a clip, or move the start to find the chorus. Maximum 30 seconds.
裁剪选区|裁剪選區|Trim selection
裁剪起点|裁剪起點|Clip start
片段时长|片段時長|Clip duration
试听选区|試聽選區|Preview selection
导出为 CAF，保存在共享容器，并同步系统铃声副本。Apple Music 订阅与其他 DRM 音频不支持导入。|匯出為 CAF，儲存在共享容器，並同步系統鈴聲副本。Apple Music 訂閱與其他 DRM 音訊不支援匯入。|Export as CAF to the shared container with a system sound copy. Apple Music subscription tracks and other DRM audio cannot be imported.
正在分析音频波形…|正在分析音訊波形…|Analyzing waveform…
裁剪铃声|裁剪鈴聲|Trim sound
音频波形|音訊波形|Audio waveform
自定义铃声|自訂鈴聲|Custom sound
无法读取音频。请使用未受 DRM 保护的 MP3、FLAC、M4A 或 WAV 文件。|無法讀取音訊。請使用未受 DRM 保護的 MP3、FLAC、M4A 或 WAV 檔案。|Cannot read audio. Use an unprotected MP3, FLAC, M4A or WAV file.
裁剪起点必须小于音频总时长。|裁剪起點必須小於音訊總時長。|The clip must start before the end of the audio.
录制你的起床声音|錄製你的起床聲音|Record your wake-up sound
最多录制 5 分钟，完成后可选取最长 30 秒作为铃声。|最多錄製 5 分鐘，完成後可選取最長 30 秒作為鈴聲。|Record up to 5 minutes, then select up to 30 seconds for your alarm.
完成录音并裁剪|完成錄音並裁剪|Finish and trim
开始录音|開始錄音|Start recording
录音|錄音|Record
麦克风权限未开启，请在系统设置中允许录音。|麥克風權限未開啟，請在系統設定中允許錄音。|Microphone access is off. Allow recording in Settings.
系统闹钟|系統鬧鐘|System alarms
已获得闹钟权限|已獲得鬧鐘權限|Alarm permission granted
未获得闹钟权限|未獲得鬧鐘權限|Alarm permission not granted
授权并同步|授權並同步|Authorize and sync
打开系统设置|開啟系統設定|Open Settings
已登记的系统闹钟由 AlarmKit 管理，不依赖应用后台保活。滚动排程的补充需要重新打开应用，系统后台刷新不能保证执行。|已登記的系統鬧鐘由 AlarmKit 管理，不依賴應用背景執行。滾動排程須重新開啟應用補充，無法保證背景更新。|AlarmKit manages registered alarms without keeping the app running. Open the app to replenish schedules; background refresh is not guaranteed.
桌面组件与灵动岛|桌面小工具與動態島|Widgets and Dynamic Island
假期倒计时地区|假期倒數地區|Holiday countdown region
长按桌面，添加“假日清晨”小组件。支持小、中、大号，显示下一次响铃和假期倒计时。|長按主畫面，加入「假日清晨」小工具。支援小、中、大尺寸，顯示下次響鈴與假期倒數。|Touch and hold the Home Screen to add Holiday Morning in small, medium or large, showing your next alarm and holiday countdown.
灵动岛与锁屏活动在贪睡倒计时阶段显示。需允许实时活动且设备支持；组件刷新由系统决定，不用于后台补排。|動態島與鎖定畫面活動於貪睡倒數時顯示。須允許即時動態且裝置支援；小工具更新由系統決定，不用於背景補排。|Live Activities appear during snooze countdowns on supported devices with permission. The system controls widget refreshes; widgets do not replenish alarms.
离线数据与来源|離線資料與來源|Offline data and sources
香港为公众假期，不等同于法定假日。美国为全国公共假日；德国支持全国与巴伐利亚州示例，不代表全欧洲。请以官方公告及雇主安排为准。|香港為公眾假期，不等同於法定假日。美國為全國公眾假期；德國支援全國及巴伐利亞州範例，不代表全歐洲。請以官方公告及僱主安排為準。|Hong Kong general holidays differ from statutory holidays. US data covers nationwide public holidays; German data includes national and Bavarian examples, not all of Europe. Follow official notices and employer policies.
当前版本|目前版本|About this version
iOS 26+ · 本地优先体验版|iOS 26+ · 本機優先體驗版|iOS 26+ · Local-first preview
音频与录音只保存在本机共享容器，不上传。未接入内购或年度数据自动更新。|音訊與錄音僅儲存在本機共享容器，不上傳。尚無內購或年度資料自動更新。|Audio and recordings stay in the local shared container and are not uploaded. No in-app purchases or automatic annual data updates.
中国大陆 · 含调休|中國大陸 · 含調休|Mainland China · make-up workdays
香港 · 公众假期|香港 · 公眾假期|Hong Kong · general holidays
美国 · 联邦假日|美國 · 聯邦假日|United States · federal holidays
德国 · 全国假日|德國 · 全國假日|Germany · national holidays
德国 · 巴伐利亚州|德國 · 巴伐利亞州|Germany · Bavaria
假期日历|假期日曆|Holiday calendar
查看规则|檢視規則|Preview rules
地区模板 · 双休|地區範本 · 週末休息|Region template · weekends off
假期地区|假期地區|Holiday region
休|休|Off
班|班|Work
手动|手動|Manual
已排程|已排程|Scheduled
该年份缺少假期数据，以下仅为基础作息，智能闹钟不会排程。|該年份缺少假期資料，以下僅為基本作息，智慧鬧鐘不會排程。|Holiday data is missing for this year. Only the weekly schedule is shown; smart alarms are not scheduled.
恢复地区规则|恢復地區規則|Restore regional rules
班/休表示所选规则的日期属性，不代表闹钟已开启。彩色圆点表示应用上次确认的系统排程；手动覆盖对全部闹钟生效。多地区以任一地区放假优先。|班／休表示所選規則的日期屬性，不代表鬧鐘已開啟。彩色圓點為上次確認的系統排程；手動覆寫適用全部鬧鐘。多地區任一放假優先。|Work/Off indicates the selected rules, not whether an alarm is enabled. Dots mark last-confirmed system alarms. Manual overrides affect all alarms; any region’s holiday takes priority.
桌面组件使用此地区|桌面小工具使用此地區|Use this region for widgets
待更新|待更新|Unknown
数据待更新|資料待更新|Data unavailable
手动覆盖|手動覆寫|Manual override
已有系统闹钟|已有系統鬧鐘|System alarm registered
手动工作日|手動工作日|Manual workday
手动休息日|手動休息日|Manual day off
常规工作日|一般工作日|Regular workday
每周休息日|每週休息日|Weekly day off
香港公众假期 · 星期日|香港公眾假期 · 星期日|Hong Kong general holiday · Sunday
数据读取失败，请先备份并修复本地数据。|資料讀取失敗，請先備份並修復本機資料。|Cannot read saved data. Back up and repair the local data first.
体验版最多保存 8 个闹钟。|體驗版最多儲存 8 個鬧鐘。|This preview supports up to 8 alarms.
尚未获得闹钟权限，请在系统设置中允许本应用使用闹钟。|尚未獲得鬧鐘權限，請在系統設定允許此應用使用鬧鐘。|Alarm permission is not granted. Allow alarms for this app in Settings.
起床时间到了|起床時間到了|Time to wake up
再休息一会儿|再休息一會兒|Rest a little longer
闹钟已暂停|鬧鐘已暫停|Alarm paused
倒计时已暂停|倒數已暫停|Countdown paused
已暂停|已暫停|Paused
安心休息，准时醒来|安心休息，準時醒來|Rest easy. Wake on time.
停止本次闹钟|停止本次鬧鐘|Stop this alarm
停止假日闹钟|停止假日鬧鐘|Stop Holiday Alarm
同步贪睡时间|同步貪睡時間|Sync snooze time
系统闹钟 ID|系統鬧鐘 ID|System alarm ID
下一次响铃 · 上次确认|下次響鈴 · 上次確認|Next alarm · last confirmed
排程待同步|排程待同步|Schedule needs sync
暂无后续排程|暫無後續排程|No upcoming alarms
请授权系统闹钟|請授權系統鬧鐘|Allow system alarms
打开应用设置闹钟|開啟應用設定鬧鐘|Open app to set an alarm
打开应用查看假期|開啟應用檢視假期|Open app for holidays
请先打开应用同步|請先開啟應用同步|Open the app to sync
距离下个假期|距離下個假期|Until the next holiday
天|天|days
假期数据待更新|假期資料待更新|Holiday data unavailable
接下来的清晨|接下來的清晨|Upcoming mornings
暂无后续排程，打开应用设置或补充。|暫無後續排程，開啟應用設定或補充。|No upcoming alarms. Open the app to set or replenish them.
打开应用，确认你的下一次清晨。|開啟應用，確認你的下一個清晨。|Open the app to confirm your next morning.
请先打开应用设置并同步|請先開啟應用設定並同步|Open the app to set up and sync
请打开应用授权系统闹钟|請開啟應用授權系統鬧鐘|Open the app to allow alarms
数据待确认 · 轻点打开应用同步|資料待確認 · 點一下開啟應用同步|Needs confirmation · tap to sync
暂无后续排程 · 打开应用设置或补充|暫無後續排程 · 開啟應用設定或補充|No upcoming alarms · open app to replenish
上次确认已登记 · 打开应用可补充排程|上次確認已登記 · 開啟應用可補充排程|Last confirmed · open app to replenish
下一次响铃、假期倒计时，把安心留给清晨。假期地区可在应用设置中选择。|下次響鈴與假期倒數，把安心留給清晨。可於應用設定選擇地區。|Your next alarm and holiday countdown. Choose the holiday region in app settings.
小号|小尺寸|Small
中号|中尺寸|Medium
大号|大尺寸|Large
"""

# Explicit format strings: preserve specifier types across all three locales.
FORMATS = """
edition.alarmLimit|当前版本最多新建至 %lld 个闹钟。|目前版本最多新增至 %lld 個鬧鐘。|This edition allows up to %lld alarms.
schedule.impact|规则预览：涉及 %lld 个启用闹钟，预计取消 %lld 次已登记提醒，首次预计 %@|規則預覽：涉及 %lld 個啟用鬧鐘，預計取消 %lld 次已登記提醒，首次預計 %@|Rule preview: %lld enabled alarms, %lld registered reminders expected to be cancelled, first expected: %@
schedule.result|本次目标：已登记 %lld 次，未登记 %lld 次；取消失败 %lld 次|本次目標：已登記 %lld 次，未登記 %lld 次；取消失敗 %lld 次|Sync targets: %lld registered, %lld not registered, %lld cancellation failures
schedule.next|下一次已登记：%@|下一次已登記：%@|Next registered: %@
schedule.missing|预计 %@ · %@|預計 %@ · %@|Expected %@ · %@
cycle.summary|上 %lld 天 · 休 %lld 天|上 %lld 天 · 休 %lld 天|%lld days on · %lld days off
cycle.rest|休息 %lld 天|休息 %lld 天|%lld rest days
calendar.reasonRegistered|%@，已登记 %@|%@，已登記 %@|%@ · Registered for %@
calendar.skipped|因%@跳过|因%@略過|Skipped: %@
calendar.reasonPending|%@ · %@|%@ · %@|%@ · %@
snooze.minutes|%d 分钟|%d 分鐘|%d min
snooze.button|稍后 %d 分钟|稍後 %d 分鐘|Snooze %d min
alarm.next|下一次系统闹钟 · %@|下次系統鬧鐘 · %@|Next system alarm · %@
alarm.queued|系统已登记 %d 次|系統已登記 %d 次|%d occurrences registered
alarm.enable|%@ 启用闹钟|%@ 啟用鬧鐘|Enable %@ alarm
alarm.last|当前最远排程：%@|目前最遠排程：%@|Scheduled through: %@
audio.total|总时长：%.1f 秒|總時長：%.1f 秒|Total: %.1f seconds
audio.start|起点：%.1f 秒|起點：%.1f 秒|Start: %.1f seconds
audio.duration|片段：%.1f 秒|片段：%.1f 秒|Clip: %.1f seconds
audio.recorded|已录制 %.0f 秒|已錄製 %.0f 秒|Recorded %.0f seconds
audio.caf|CAF · %.1f 秒|CAF · %.1f 秒|CAF · %.1f seconds
settings.years|覆盖年份：%@|涵蓋年份：%@|Years covered: %@
settings.source|%@ 年数据来源 ↗|%@ 年資料來源 ↗|%@ source ↗
calendar.decision|%@ · %@|%@ · %@|%@ · %@
calendar.registered|系统已登记 · %@|系統已登記 · %@|System alarm · %@
calendar.rest|%@休息，所有闹钟不响|%@休息，所有鬧鐘不響|Take %@ off — silence all alarms
calendar.work|%@上班，所有闹钟照常响|%@上班，所有鬧鐘照常響|Work on %@ — ring all alarms
calendar.region|组件当前地区：%@|小工具目前地區：%@|Widget region: %@
holiday.makeup|%@ · 调休补班|%@ · 調休補班|%@ · make-up workday
holiday.today|今天 · %@|今天 · %@|Today · %@
holiday.countdown|距%@ %d天|距%@ %d天|%@ in %d days
error.load|本地数据读取失败，已停止写入以保护原文件：%@|本機資料讀取失敗，已停止寫入以保護原檔：%@|Cannot read saved data. Writes stopped to protect the original: %@
error.widget|组件同步失败，请检查 App Group 签名：%@|小工具同步失敗，請檢查 App Group 簽名：%@|Widget sync failed. Check App Group signing: %@
error.operation|操作未全部完成，请检查后重新同步：%@|操作未全部完成，請檢查後重新同步：%@|The operation was incomplete. Check and sync again: %@
error.audio|音频导入失败：%@|音訊匯入失敗：%@|Audio import failed: %@
"""

HOLIDAYS = """
元旦|元旦|New Year’s Day
情人节|情人節|Valentine’s Day
国际妇女节|國際婦女節|International Women’s Day
愚人节|愚人節|April Fools’ Day
青年节|青年節|Youth Day
儿童节|兒童節|Children’s Day
建党节|建黨節|CPC Founding Day
建军节|建軍節|Army Day
教师节|教師節|Teachers’ Day
万圣夜|萬聖夜|Halloween
平安夜|平安夜|Christmas Eve
跨年夜|跨年夜|New Year’s Eve
母亲节|母親節|Mother’s Day
父亲节|父親節|Father’s Day
元宵节|元宵節|Lantern Festival
七夕节|七夕節|Qixi Festival
春节|春節|Spring Festival
清明节|清明節|Ching Ming Festival
劳动节|勞動節|Labour Day
端午节|端午節|Dragon Boat Festival
中秋节|中秋節|Mid-Autumn Festival
国庆节|國慶節|National Day
国庆日|國慶日|National Day
农历年初一|農曆年初一|Lunar New Year’s Day
农历年初二|農曆年初二|Second day of Lunar New Year
农历年初三|農曆年初三|Third day of Lunar New Year
农历年初四|農曆年初四|Fourth day of Lunar New Year
耶稣受难节|耶穌受難節|Good Friday
耶稣受难节翌日|耶穌受難節翌日|Day following Good Friday
清明节补假|清明節補假|Ching Ming substitute holiday
复活节补假|復活節補假|Easter substitute holiday
复活节星期一|復活節星期一|Easter Monday
佛诞|佛誕|Birthday of the Buddha
佛诞补假|佛誕補假|Buddha’s Birthday substitute holiday
香港特别行政区成立纪念日|香港特別行政區成立紀念日|Hong Kong SAR Establishment Day
中秋节翌日|中秋節翌日|Day following Mid-Autumn Festival
重阳节|重陽節|Chung Yeung Festival
重阳节补假|重陽節補假|Chung Yeung substitute holiday
圣诞节|聖誕節|Christmas Day
圣诞节补假|聖誕節補假|Christmas substitute holiday
圣诞节后首个周日以外的日子|聖誕節後首個周日以外的日子|First weekday after Christmas Day
"""

EN_HOLIDAYS = """
The first day of January|元旦|元旦
Lunar New Year’s Day|农历年初一|農曆年初一
The second day of Lunar New Year|农历年初二|農曆年初二
The third day of Lunar New Year|农历年初三|農曆年初三
The fourth day of Lunar New Year|农历年初四|農曆年初四
Ching Ming Festival|清明节|清明節
The day following Good Friday|耶稣受难节翌日|耶穌受難節翌日
The day following Ching Ming Festival|清明节补假|清明節補假
The day following Easter Monday|复活节补假|復活節補假
Labour Day|劳动节|勞動節
The Birthday of the Buddha|佛诞|佛誕
The day following the Birthday of the Buddha|佛诞补假|佛誕補假
Tuen Ng Festival|端午节|端午節
Hong Kong Special Administrative Region Establishment Day|香港特区成立纪念日|香港特區成立紀念日
National Day|国庆日|國慶日
The day following the Chinese Mid-Autumn Festival|中秋节翌日|中秋節翌日
Chung Yeung Festival|重阳节|重陽節
The day following Chung Yeung Festival|重阳节补假|重陽節補假
The first weekday after Christmas Day|圣诞节翌日补假|聖誕節翌日補假
New Year's Day|元旦|元旦
Martin Luther King, Jr. Day|马丁·路德·金纪念日|馬丁·路德·金紀念日
Washington's Birthday|华盛顿诞辰纪念日|華盛頓誕辰紀念日
Labor Day|劳动节|勞動節
Columbus Day|哥伦布日|哥倫布日
Presidents Day|总统日|總統日
Memorial Day|阵亡将士纪念日|陣亡將士紀念日
Juneteenth National Independence Day|六月节|六月節
Independence Day|独立日|獨立日
Labour Day|劳动节|勞動節
Veterans Day|退伍军人节|退伍軍人節
Thanksgiving Day|感恩节|感恩節
Christmas Day|圣诞节|聖誕節
Good Friday|耶稣受难节|耶穌受難節
Easter Monday|复活节星期一|復活節星期一
Ascension Day|耶稣升天节|耶穌升天節
Whit Monday|圣灵降临节星期一|聖靈降臨節星期一
German Unity Day|德国统一日|德國統一日
Epiphany|主显节|主顯節
Corpus Christi|基督圣体节|基督聖體節
All Saints' Day|诸圣节|諸聖節
St. Stephen's Day|圣斯德望节|聖斯德望節
"""

strings = {}
def put(key, hans, hant, en):
    strings[key] = {"extractionState": "manual", "localizations": {
        lang: {"stringUnit": {"state": "translated", "value": value}}
        for lang, value in [("zh-Hans", hans), ("zh-Hant", hant), ("en", en)]}}

for line in (ROWS + HOLIDAYS).strip().splitlines():
    if line.strip():
        hans, hant, en = line.split("|")
        put(hans, hans, hant, en)
for line in FORMATS.strip().splitlines():
    put(*line.split("|"))
for line in EN_HOLIDAYS.strip().splitlines():
    en, hans, hant = line.split("|")
    put(en, hans, hant, en)

catalog = json.dumps({"sourceLanguage": "zh-Hans", "strings": strings, "version": "1.0"},
                     ensure_ascii=False, indent=2, sort_keys=True, separators=(",", " : ")) + "\n"
for folder in ["MGHolidayAlarm/Resources/Localization", "AlarmWidget/Resources"]:
    target = ROOT / folder / "Localizable.xcstrings"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(catalog)

permissions = {
    "zh-Hans": {"CFBundleDisplayName": "假日闹钟", "NSAlarmKitUsageDescription": "按您的工作日及假期规则设置系统闹钟，应用未运行时也能提醒。", "NSMicrophoneUsageDescription": "录制您自己的声音，并裁剪为闹钟铃声。"},
    "zh-Hant": {"CFBundleDisplayName": "假日鬧鐘", "NSAlarmKitUsageDescription": "依您的工作日與假期規則設定系統鬧鐘，應用未執行時也能提醒。", "NSMicrophoneUsageDescription": "錄製您自己的聲音，並裁剪為鬧鐘鈴聲。"},
    "en": {"CFBundleDisplayName": "Holiday Alarm", "NSAlarmKitUsageDescription": "Schedule system alarms using your workday and holiday rules, even when the app is not running.", "NSMicrophoneUsageDescription": "Record your own audio and trim it into an alarm sound."}
}
for lang, values in permissions.items():
    for folder in ["MGHolidayAlarm/Resources", "AlarmWidget/Resources"]:
        directory = ROOT / folder / (lang + ".lproj")
        directory.mkdir(parents=True, exist_ok=True)
        directory.joinpath("InfoPlist.strings").write_text("\n".join(json.dumps(k, ensure_ascii=False) + " = " + json.dumps(v, ensure_ascii=False) + ";" for k, v in values.items()) + "\n")
print(f"Generated {len(strings)} reviewed keys in 3 languages")

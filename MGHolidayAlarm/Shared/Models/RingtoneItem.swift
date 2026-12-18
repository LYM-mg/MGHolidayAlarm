//
//  RingtoneItem.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import Foundation

enum RingtoneSource: String, Codable, Sendable {
    case bundled       // App 内置白噪音/音乐
    case imported      // 用户从文件 App 导入并裁剪的音频
    case recorded      // 用户麦克风录音
}

/// 铃声模型（内置 + 用户自定义导入）
struct RingtoneItem: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    let source: RingtoneSource
    let fileName: String           // 存在 Shared App Group/Sounds/ 下的文件名（如 "xxx.m4a"）
    let duration: TimeInterval     // 实际时长（秒），系统闹钟建议 <= 30s
    let createdAt: Date

    /// 供 AlarmKit / 通知读取的完整路径
    func fileURL(in containerURL: URL) -> URL {
        containerURL
            .appendingPathComponent("Sounds", isDirectory: true)
            .appendingPathComponent(fileName)
    }
}

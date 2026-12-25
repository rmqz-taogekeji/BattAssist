// SPDX-License-Identifier: GPL-3.0-only
import Foundation

/// 简体中文为开发基准语（CFBundleDevelopmentRegion = zh-Hans），不建 zh-Hans 表，
/// 查不到时直接回落到键本身（即简体原文）。en / zh-Hant 由各自 Localizable.strings 提供。
func L(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

func Lf(_ key: String, _ args: CVarArg...) -> String {
    String(format: NSLocalizedString(key, comment: ""), arguments: args)
}

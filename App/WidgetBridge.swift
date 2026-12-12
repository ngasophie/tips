import Foundation
import WidgetKit
import CountedCore

/// Hands the numbers the widget shows to the widget extension through the App Group.
enum WidgetBridge {
    static let group = "group.com.ngatrinh.counted"

    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("widget.json")
    }

    static func publish(_ snapshot: WidgetSnapshot) {
        guard let url, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

import AppKit
import ApplicationServices

/// Reads button labels of another app's windows. It never reads text fields or message text.
enum AccessibilityScanner {
    static func buttonLabels(pid: pid_t, limit: Int = 6000) -> [String] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        // Electron apps build their accessibility tree only after being asked.
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)

        var queue = attribute(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
        var labels: [String] = []
        var index = 0
        while index < queue.count && index < limit {
            let element = queue[index]
            index += 1
            if attribute(element, kAXRoleAttribute) as? String == kAXButtonRole {
                for name in [kAXTitleAttribute, kAXDescriptionAttribute] {
                    if let label = attribute(element, name) as? String, !label.isEmpty { labels.append(label) }
                }
            }
            queue.append(contentsOf: attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [])
        }
        return labels
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
}

import AppKit
import ScreenCaptureKit

/// Captures pictures of menu bar icons with ScreenCaptureKit (needs Screen Recording permission).
@MainActor
enum IconCapturer {
    static func capture(_ items: [MenuBarItem]) async -> [String: CapturedIcon] {
        guard !items.isEmpty, CGPreflightScreenCaptureAccess() else { return [:] }
        guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false) else {
            return [:]
        }

        let statusLevel = Int(CGWindowLevelForKey(.statusWindow))
        let statusWindows = content.windows.filter { $0.windowLayer == statusLevel }
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        var result: [String: CapturedIcon] = [:]

        for item in items {
            let matches = statusWindows.filter {
                abs($0.frame.minX - item.frame.minX) < 3 && abs($0.frame.width - item.frame.width) < 3
            }
            // Prefer the window owned by the item's app; fall back to any window at the same spot.
            guard let window = matches.first(where: { $0.owningApplication?.processID == item.pid }) ?? matches.first else {
                continue
            }

            let filter = SCContentFilter(desktopIndependentWindow: window)
            let config = SCStreamConfiguration()
            config.width = max(1, Int(window.frame.width * scale))
            config.height = max(1, Int(window.frame.height * scale))
            config.showsCursor = false
            config.ignoreShadowsSingleWindow = true

            guard let cgImage = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) else {
                continue
            }
            let image = NSImage(cgImage: cgImage, size: window.frame.size)
            result[item.id] = CapturedIcon(image: image, isLight: isMostlyLight(cgImage))
        }
        return result
    }

    /// Averages the visible pixels to decide whether the icon is light (drawn for a dark menu bar).
    private static func isMostlyLight(_ image: CGImage) -> Bool {
        let width = 16, height = 16
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        var luminance = 0.0
        var coverage = 0.0

        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }

        for i in stride(from: 0, to: pixels.count, by: 4) {
            let alpha = Double(pixels[i + 3]) / 255
            guard alpha > 0.05 else { continue }
            let r = Double(pixels[i]) / 255 / alpha
            let g = Double(pixels[i + 1]) / 255 / alpha
            let b = Double(pixels[i + 2]) / 255 / alpha
            luminance += (0.299 * r + 0.587 * g + 0.114 * b) * alpha
            coverage += alpha
        }
        return coverage > 0 && luminance / coverage > 0.6
    }
}

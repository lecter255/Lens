import CoreGraphics
import Foundation

// Conversions between AppKit/CoreGraphics rects and SpectacleCore's `Rect`. SpectacleCore stays
// free of CoreGraphics so it can be built and tested on any platform.

extension Rect {
  init(_ rect: CGRect) {
    self.init(
      x: Double(rect.origin.x),
      y: Double(rect.origin.y),
      width: Double(rect.size.width),
      height: Double(rect.size.height))
  }
}

extension CGRect {
  init(_ rect: Rect) {
    self.init(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
  }
}

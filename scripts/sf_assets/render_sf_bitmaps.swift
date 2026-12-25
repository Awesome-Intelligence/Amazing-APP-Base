// 用 AppKit 官方 NSImage(systemSymbolName:) 按 Regular 权重、Medium 比例、pointSize=200
// 渲染每个 SF Symbols 到固定正方形（1024×1024，灰度 0=黑墨 255=白底）原始像素文件。
// 与矢量分层拼接不同，这渲染的是「最终合成的符号」，分层蒙版/白底镂空层与真机一致。
//
// 仅用于生成资产；运行：swift scripts/sf_assets/render_sf_bitmaps.swift <out_dir> <sym1> ...

import AppKit
import CoreGraphics
import Foundation

let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 2 else {
  fatalError("usage: render_sf_bitmaps.swift <out_dir> <symbol1> ...")
}
let outDir = args[0]
let names = Array(args.dropFirst())
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let side = 1024
let bytesPerRow = side
let pointSize: CGFloat = 200
// 与视觉网格对齐：100pt 符号放进 128pt 见方（1.28 留白系数）
let logicalSide = pointSize * 1.28
let pxPerPoint = CGFloat(side) / logicalSide

var missing: [String] = []

for name in names {
  guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) else {
    missing.append(name)
    continue
  }
  let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium, scale: .medium)
  let img = base.withSymbolConfiguration(cfg) ?? base

  let rgba = UnsafeMutablePointer<UInt8>.allocate(capacity: side * side * 4)
  guard let ctx = CGContext(
    data: rgba,
    width: side,
    height: side,
    bitsPerComponent: 8,
    bytesPerRow: side * 4,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
  ) else {
    rgba.deallocate()
    missing.append(name)
    continue
  }

  ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
  ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
  ctx.interpolationQuality = .high

  let aqua = NSAppearance(named: .aqua)!
  aqua.performAsCurrentDrawingAppearance {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    let drawRect = CGRect(
      x: (CGFloat(side) - img.size.width * pxPerPoint) / 2,
      y: (CGFloat(side) - img.size.height * pxPerPoint) / 2,
      width: img.size.width * pxPerPoint,
      height: img.size.height * pxPerPoint
    )
    img.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
  }

  let data = NSMutableData(length: side * side)!
  let out = data.mutableBytes.bindMemory(to: UInt8.self, capacity: side * side)
  for i in 0..<(side * side) {
    out[i] = rgba[i * 4]
  }
  rgba.deallocate()
  try! data.write(to: URL(fileURLWithPath: "\(outDir)/\(name).gray"))
}

print("Rendered \(names.count - missing.count)/\(names.count) bitmaps; missing: \(missing)")

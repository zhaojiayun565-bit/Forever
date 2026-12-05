#!/usr/bin/env swift
//
// make_light_wallpaper.swift
//
// Writes the light blush wallpaper (#FFE3EC top → #FFF6F8 bottom) as an opaque sRGB PNG
// at 1320×2868 (6.9" iPhone).
//
// Usage: swift scripts/make_light_wallpaper.swift <output.png>
//

import AppKit

let outputPath = CommandLine.arguments.dropFirst().first ?? "wallpaper-light.png"
let width = 1320
let height = 2868

guard let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
          data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
          space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
      ) else {
    fatalError("Could not create bitmap context")
}

let top = CGColor(srgbRed: 1.0, green: 0xE3 / 255.0, blue: 0xEC / 255.0, alpha: 1)
let bottom = CGColor(srgbRed: 1.0, green: 0xF6 / 255.0, blue: 0xF8 / 255.0, alpha: 1)
let gradient = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: [0, 1])!
// CoreGraphics' origin is bottom-left, so the top color starts at y = height.
context.drawLinearGradient(
    gradient,
    start: CGPoint(x: 0, y: height),
    end: CGPoint(x: 0, y: 0),
    options: []
)

let image = context.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
guard let data = rep.representation(using: .png, properties: [:]) else {
    fatalError("PNG encoding failed")
}
try data.write(to: URL(fileURLWithPath: outputPath))
print("Wrote \(outputPath)")

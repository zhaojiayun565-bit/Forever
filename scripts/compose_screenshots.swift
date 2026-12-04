#!/usr/bin/env swift
//
//  compose_screenshots.swift
//  Forever
//
//  Composites raw app screenshots into the Night Heart framed format for App Store.
//  Usage: swift compose_screenshots.swift <input_dir> <output_dir>
//
//  Expects raw screenshots named: 01-us.png, 02-widgets.png, etc.
//  Outputs: 01-every-day-counts.png, 02-widgets.png, etc.
//

import AppKit
import CoreGraphics
import CoreText
import Foundation

// MARK: - Constants

let outputWidth: CGFloat = 1320
let outputHeight: CGFloat = 2868
let deviceFrameWidth: CGFloat = outputWidth * 0.84 // ~84% of canvas width
let deviceCornerRadius: CGFloat = 55
let deviceBezelWidth: CGFloat = 12

// Night Heart gradient colors
let gradientTop = NSColor(red: 0x12/255.0, green: 0x0A/255.0, blue: 0x24/255.0, alpha: 1.0)
let gradientMid = NSColor(red: 0x1F/255.0, green: 0x0F/255.0, blue: 0x38/255.0, alpha: 1.0)
let gradientBottom = NSColor(red: 0x47/255.0, green: 0x1A/255.0, blue: 0x3D/255.0, alpha: 1.0)

// Pink glow color
let glowColor = NSColor(red: 0xFF/255.0, green: 0x73/255.0, blue: 0x9E/255.0, alpha: 0.25)

// Text colors
let headlineColor = NSColor.white
let subheadColor = NSColor(red: 0xFF/255.0, green: 0x9A/255.0, blue: 0xAD/255.0, alpha: 1.0)

// Typography
let headlineFontSize: CGFloat = 118
let subheadFontSize: CGFloat = 54

// MARK: - Screenshot Data

struct ScreenshotInfo {
    let inputName: String
    let outputName: String
    let headline: String
    let subhead: String
}

let screenshots: [ScreenshotInfo] = [
    ScreenshotInfo(inputName: "01-us", outputName: "01-every-day-counts", headline: "Every day counts", subhead: "See your days together at a glance"),
    ScreenshotInfo(inputName: "02-widgets", outputName: "02-widgets", headline: "Five widgets, always close", subhead: "Home Screen and Lock Screen"),
    ScreenshotInfo(inputName: "03-distance", outputName: "03-distance", headline: "How far apart are you?", subhead: "Right on the Home or Lock Screen"),
    ScreenshotInfo(inputName: "04-map", outputName: "04-map", headline: "Pin the moments that matter", subhead: "Photos, notes, and places you share"),
    ScreenshotInfo(inputName: "05-drawing", outputName: "05-drawing", headline: "Leave a note on their Home Screen", subhead: "Draw together in real time"),
    ScreenshotInfo(inputName: "06-message", outputName: "06-message", headline: "A love note at a glance", subhead: "Short messages on the Lock Screen"),
    ScreenshotInfo(inputName: "07-question", outputName: "07-question", headline: "One question, two answers", subhead: "Reveal them together"),
    ScreenshotInfo(inputName: "08-pairing", outputName: "08-pairing", headline: "Connect with a six-digit code", subhead: "Share it, then link your phones"),
]

// MARK: - Compositing Functions

func createGradientBackground(context: CGContext) {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        gradientTop.cgColor,
        gradientMid.cgColor,
        gradientBottom.cgColor
    ] as CFArray
    let locations: [CGFloat] = [0.0, 0.5, 1.0]
    
    guard let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) else {
        return
    }
    
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: outputWidth / 2, y: outputHeight),
        end: CGPoint(x: outputWidth / 2, y: 0),
        options: []
    )
}

func drawHeartGlow(context: CGContext, centerY: CGFloat) {
    let centerX = outputWidth / 2
    let glowRadius: CGFloat = 450
    
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        glowColor.cgColor,
        glowColor.withAlphaComponent(0.0).cgColor
    ] as CFArray
    let locations: [CGFloat] = [0.0, 1.0]
    
    guard let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) else {
        return
    }
    
    context.drawRadialGradient(
        gradient,
        startCenter: CGPoint(x: centerX, y: centerY),
        startRadius: 0,
        endCenter: CGPoint(x: centerX, y: centerY),
        endRadius: glowRadius,
        options: []
    )
}

func drawText(context: CGContext, text: String, font: NSFont, color: NSColor, maxWidth: CGFloat, centerX: CGFloat, topY: CGFloat) -> CGFloat {
    let paragraphStyle = NSMutableParagraphStyle()
    paragraphStyle.alignment = .center
    paragraphStyle.lineBreakMode = .byWordWrapping
    
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: paragraphStyle
    ]
    
    let attributedString = NSAttributedString(string: text, attributes: attributes)
    let framesetter = CTFramesetterCreateWithAttributedString(attributedString)
    
    let constraintSize = CGSize(width: maxWidth, height: .greatestFiniteMagnitude)
    let textSize = CTFramesetterSuggestFrameSizeWithConstraints(framesetter, CFRangeMake(0, 0), nil, constraintSize, nil)
    
    let textRect = CGRect(
        x: centerX - maxWidth / 2,
        y: topY - textSize.height,
        width: maxWidth,
        height: textSize.height
    )
    
    let path = CGPath(rect: textRect, transform: nil)
    let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, nil)
    
    CTFrameDraw(frame, context)
    
    return textSize.height
}

func drawDeviceFrame(context: CGContext, screenshot: CGImage, deviceY: CGFloat) {
    let deviceHeight = deviceFrameWidth * (CGFloat(screenshot.height) / CGFloat(screenshot.width))
    let deviceX = (outputWidth - deviceFrameWidth) / 2
    
    // Device outer frame (dark bezel)
    let outerRect = CGRect(
        x: deviceX - deviceBezelWidth,
        y: deviceY - deviceBezelWidth,
        width: deviceFrameWidth + deviceBezelWidth * 2,
        height: deviceHeight + deviceBezelWidth * 2
    )
    
    let outerPath = CGPath(roundedRect: outerRect, cornerWidth: deviceCornerRadius + deviceBezelWidth, cornerHeight: deviceCornerRadius + deviceBezelWidth, transform: nil)
    
    context.setFillColor(NSColor(white: 0.08, alpha: 1.0).cgColor)
    context.addPath(outerPath)
    context.fillPath()
    
    // Device inner frame with screenshot
    let innerRect = CGRect(
        x: deviceX,
        y: deviceY,
        width: deviceFrameWidth,
        height: deviceHeight
    )
    
    let innerPath = CGPath(roundedRect: innerRect, cornerWidth: deviceCornerRadius, cornerHeight: deviceCornerRadius, transform: nil)
    
    context.saveGState()
    context.addPath(innerPath)
    context.clip()
    context.draw(screenshot, in: innerRect)
    context.restoreGState()
    
    // Subtle inner border
    context.setStrokeColor(NSColor(white: 0.2, alpha: 0.3).cgColor)
    context.setLineWidth(1)
    context.addPath(innerPath)
    context.strokePath()
    
    // Drop shadow under device
    let shadowColor = NSColor(white: 0, alpha: 0.4).cgColor
    context.setShadow(offset: CGSize(width: 0, height: -20), blur: 40, color: shadowColor)
}

func composeScreenshot(info: ScreenshotInfo, inputDir: String, outputDir: String) -> Bool {
    let inputPath = "\(inputDir)/\(info.inputName).png"
    let outputPath = "\(outputDir)/\(info.outputName).png"
    
    guard let imageSource = CGImageSourceCreateWithURL(URL(fileURLWithPath: inputPath) as CFURL, nil),
          let screenshot = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
        print("Error: Could not load \(inputPath)")
        return false
    }
    
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(
        data: nil,
        width: Int(outputWidth),
        height: Int(outputHeight),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else {
        print("Error: Could not create graphics context")
        return false
    }
    
    // Flip coordinate system for text rendering
    context.translateBy(x: 0, y: outputHeight)
    context.scaleBy(x: 1, y: -1)
    
    // Draw gradient background
    context.saveGState()
    context.translateBy(x: 0, y: outputHeight)
    context.scaleBy(x: 1, y: -1)
    createGradientBackground(context: context)
    context.restoreGState()
    
    // Calculate device frame position
    let deviceScale = deviceFrameWidth / CGFloat(screenshot.width)
    let deviceHeight = CGFloat(screenshot.height) * deviceScale
    let deviceY: CGFloat = 100 // Bottom margin, may bleed off bottom
    
    // Draw heart glow behind device
    let glowCenterY = deviceY + deviceHeight * 0.4
    context.saveGState()
    context.translateBy(x: 0, y: outputHeight)
    context.scaleBy(x: 1, y: -1)
    drawHeartGlow(context: context, centerY: outputHeight - glowCenterY)
    context.restoreGState()
    
    // Draw device frame with screenshot
    context.saveGState()
    context.translateBy(x: 0, y: outputHeight)
    context.scaleBy(x: 1, y: -1)
    drawDeviceFrame(context: context, screenshot: screenshot, deviceY: outputHeight - deviceY - deviceHeight)
    context.restoreGState()
    
    // Typography
    let textMaxWidth = outputWidth * 0.85
    let topMargin: CGFloat = 160
    
    // Try to load Gill Sans, fall back to system font
    let headlineFont = NSFont(name: "GillSans-SemiBold", size: headlineFontSize) 
        ?? NSFont.boldSystemFont(ofSize: headlineFontSize)
    let subheadFont = NSFont(name: "GillSans", size: subheadFontSize) 
        ?? NSFont.systemFont(ofSize: subheadFontSize)
    
    // Draw headline
    let headlineHeight = drawText(
        context: context,
        text: info.headline,
        font: headlineFont,
        color: headlineColor,
        maxWidth: textMaxWidth,
        centerX: outputWidth / 2,
        topY: outputHeight - topMargin
    )
    
    // Draw subhead below headline
    let subheadTopY = outputHeight - topMargin - headlineHeight - 20
    _ = drawText(
        context: context,
        text: info.subhead,
        font: subheadFont,
        color: subheadColor,
        maxWidth: textMaxWidth,
        centerX: outputWidth / 2,
        topY: subheadTopY
    )
    
    // Create output image
    guard let outputImage = context.makeImage() else {
        print("Error: Could not create output image")
        return false
    }
    
    // Save to file
    let url = URL(fileURLWithPath: outputPath)
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, kUTTypePNG, 1, nil) else {
        print("Error: Could not create image destination")
        return false
    }
    
    CGImageDestinationAddImage(destination, outputImage, nil)
    
    guard CGImageDestinationFinalize(destination) else {
        print("Error: Could not write output image")
        return false
    }
    
    print("Created: \(outputPath)")
    return true
}

// MARK: - Main

func main() {
    let args = CommandLine.arguments
    
    guard args.count >= 3 else {
        print("Usage: swift compose_screenshots.swift <input_dir> <output_dir>")
        print("  input_dir:  Directory containing raw screenshots (01-us.png, etc.)")
        print("  output_dir: Directory for framed output images")
        exit(1)
    }
    
    let inputDir = args[1]
    let outputDir = args[2]
    
    // Create output directory if needed
    let fm = FileManager.default
    if !fm.fileExists(atPath: outputDir) {
        do {
            try fm.createDirectory(atPath: outputDir, withIntermediateDirectories: true)
        } catch {
            print("Error: Could not create output directory: \(error)")
            exit(1)
        }
    }
    
    var successCount = 0
    for info in screenshots {
        if composeScreenshot(info: info, inputDir: inputDir, outputDir: outputDir) {
            successCount += 1
        }
    }
    
    print("\nComposed \(successCount)/\(screenshots.count) screenshots")
    
    if successCount != screenshots.count {
        exit(1)
    }
}

main()

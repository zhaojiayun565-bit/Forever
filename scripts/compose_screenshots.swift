#!/usr/bin/env swift
//
//  compose_screenshots.swift
//  Forever
//
//  Composites raw app screenshots into the Night Heart framed format for App Store.
//  Usage: swift compose_screenshots.swift <input_dir> <output_dir>
//

import AppKit
import CoreGraphics
import CoreText
import Foundation
import UniformTypeIdentifiers

// MARK: - Constants

let outputWidth: CGFloat = 1320
let outputHeight: CGFloat = 2868

// Device frame sizing (82% of canvas width)
let deviceFrameWidthRatio: CGFloat = 0.82
let deviceCornerRadius: CGFloat = 55
let deviceBezelWidth: CGFloat = 16
let deviceBezelColor = NSColor(white: 0.03, alpha: 1.0)
let deviceInnerBorderColor = NSColor(white: 0.25, alpha: 0.6)

// Night Heart gradient colors (top to bottom)
let gradientTop = NSColor(red: 0x12/255.0, green: 0x0A/255.0, blue: 0x24/255.0, alpha: 1.0)
let gradientMid = NSColor(red: 0x1F/255.0, green: 0x0F/255.0, blue: 0x38/255.0, alpha: 1.0)
let gradientBottom = NSColor(red: 0x47/255.0, green: 0x1A/255.0, blue: 0x3D/255.0, alpha: 1.0)

// Pink glow color
let glowColor = NSColor(red: 0xFF/255.0, green: 0x73/255.0, blue: 0x9E/255.0, alpha: 0.35)

// Text colors
let headlineColor = NSColor.white
let subheadColor = NSColor(red: 0xFF/255.0, green: 0x9A/255.0, blue: 0xAD/255.0, alpha: 1.0)

// Typography sizes
let headlineFontSize: CGFloat = 115
let subheadFontSize: CGFloat = 52

// Layout
let topMargin: CGFloat = 140
let textToDeviceGap: CGFloat = 50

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

func createGradientBackground(context: CGContext, width: CGFloat, height: CGFloat) {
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
    
    // In CG coords: Y=0 is bottom, Y=height is top
    // We want gradientTop at top (high Y) and gradientBottom at bottom (low Y)
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: width / 2, y: height),  // top
        end: CGPoint(x: width / 2, y: 0),          // bottom
        options: []
    )
}

func drawHeartGlow(context: CGContext, centerX: CGFloat, centerY: CGFloat) {
    let glowRadius: CGFloat = 550
    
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

func drawDeviceFrame(context: CGContext, screenshot: CGImage, deviceRect: CGRect) {
    let outerCornerRadius = deviceCornerRadius + deviceBezelWidth
    
    // Calculate bezel rect (larger than device rect)
    let bezelRect = deviceRect.insetBy(dx: -deviceBezelWidth, dy: -deviceBezelWidth)
    
    // Draw shadow first
    context.saveGState()
    let shadowPath = CGPath(roundedRect: bezelRect, cornerWidth: outerCornerRadius, cornerHeight: outerCornerRadius, transform: nil)
    context.setShadow(offset: CGSize(width: 0, height: -30), blur: 60, color: NSColor(white: 0, alpha: 0.6).cgColor)
    context.setFillColor(deviceBezelColor.cgColor)
    context.addPath(shadowPath)
    context.fillPath()
    context.restoreGState()
    
    // Draw bezel (outer dark frame)
    let bezelPath = CGPath(roundedRect: bezelRect, cornerWidth: outerCornerRadius, cornerHeight: outerCornerRadius, transform: nil)
    context.setFillColor(deviceBezelColor.cgColor)
    context.addPath(bezelPath)
    context.fillPath()
    
    // Clip to inner rounded rect and draw screenshot
    let screenPath = CGPath(roundedRect: deviceRect, cornerWidth: deviceCornerRadius, cornerHeight: deviceCornerRadius, transform: nil)
    context.saveGState()
    context.addPath(screenPath)
    context.clip()
    
    // Draw screenshot with correct orientation
    // CGImage has origin at TOP-LEFT in image coordinates
    // CG context has origin at BOTTOM-LEFT
    // context.draw places image's (0,0) at rect's (minX, minY) which is bottom-left of rect
    // This causes the image to appear upside-down
    
    // TEST: Draw without any transform to verify baseline
    context.draw(screenshot, in: deviceRect)
    context.restoreGState()
    
    // Draw subtle inner border
    context.setStrokeColor(deviceInnerBorderColor.cgColor)
    context.setLineWidth(2)
    context.addPath(screenPath)
    context.strokePath()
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
    
    // CoreGraphics coordinate system: Y=0 at bottom, Y=height at top
    
    // 1. Draw gradient background
    createGradientBackground(context: context, width: outputWidth, height: outputHeight)
    
    // 2. Calculate text dimensions for layout
    let textMaxWidth = outputWidth * 0.88
    
    let headlineFont = NSFont(name: "GillSans-SemiBold", size: headlineFontSize) 
        ?? NSFont.boldSystemFont(ofSize: headlineFontSize)
    let subheadFont = NSFont(name: "GillSans", size: subheadFontSize) 
        ?? NSFont.systemFont(ofSize: subheadFontSize)
    
    let headlineAttrs: [NSAttributedString.Key: Any] = [.font: headlineFont]
    let subheadAttrs: [NSAttributedString.Key: Any] = [.font: subheadFont]
    
    let headlineAttrString = NSAttributedString(string: info.headline, attributes: headlineAttrs)
    let subheadAttrString = NSAttributedString(string: info.subhead, attributes: subheadAttrs)
    
    let headlineRect = headlineAttrString.boundingRect(
        with: CGSize(width: textMaxWidth, height: .greatestFiniteMagnitude),
        options: [.usesLineFragmentOrigin],
        context: nil
    )
    let subheadRect = subheadAttrString.boundingRect(
        with: CGSize(width: textMaxWidth, height: .greatestFiniteMagnitude),
        options: [.usesLineFragmentOrigin],
        context: nil
    )
    
    let totalTextHeight = headlineRect.height + 20 + subheadRect.height
    
    // 3. Calculate device dimensions
    let deviceFrameWidth = outputWidth * deviceFrameWidthRatio
    let screenshotAspect = CGFloat(screenshot.height) / CGFloat(screenshot.width)
    let deviceFrameHeight = deviceFrameWidth * screenshotAspect
    
    // Layout (in CG coordinates where Y=0 is bottom):
    // - Text at top (high Y values)
    // - Device below text (lower Y values)
    
    // Text bottom edge (in CG coords) = outputHeight - topMargin - totalTextHeight
    let textBottomY = outputHeight - topMargin - totalTextHeight
    
    // Device top edge = text bottom - gap
    let deviceTopY = textBottomY - textToDeviceGap
    // Device bottom edge
    let deviceBottomY = deviceTopY - deviceFrameHeight
    
    // Device rect (y is the bottom edge in CG coords)
    let deviceX = (outputWidth - deviceFrameWidth) / 2
    let deviceRect = CGRect(x: deviceX, y: deviceBottomY, width: deviceFrameWidth, height: deviceFrameHeight)
    
    // 4. Draw pink glow behind device (centered on upper portion)
    let glowCenterY = deviceRect.midY + deviceFrameHeight * 0.2
    drawHeartGlow(context: context, centerX: outputWidth / 2, centerY: glowCenterY)
    
    // 5. Draw device with bezel and shadow
    drawDeviceFrame(context: context, screenshot: screenshot, deviceRect: deviceRect)
    
    // 6. Draw text using NSGraphicsContext (handles coordinate transforms properly)
    // We need to work in a flipped coordinate system for text
    NSGraphicsContext.saveGraphicsState()
    let nsContext = NSGraphicsContext(cgContext: context, flipped: false)
    NSGraphicsContext.current = nsContext
    
    // For text in CG (non-flipped) coords:
    // We draw text at (x, y) where y is the BOTTOM of the text box
    
    // Headline: draw so its top is at outputHeight - topMargin
    // In CG coords, we specify the bottom of the text rect
    let headlineY = outputHeight - topMargin - headlineRect.height
    let headlineDrawRect = CGRect(
        x: (outputWidth - textMaxWidth) / 2,
        y: headlineY,
        width: textMaxWidth,
        height: headlineRect.height
    )
    
    let headlineParagraph = NSMutableParagraphStyle()
    headlineParagraph.alignment = .center
    let headlineDrawAttrs: [NSAttributedString.Key: Any] = [
        .font: headlineFont,
        .foregroundColor: headlineColor,
        .paragraphStyle: headlineParagraph
    ]
    let headlineDrawString = NSAttributedString(string: info.headline, attributes: headlineDrawAttrs)
    headlineDrawString.draw(in: headlineDrawRect)
    
    // Subhead: 20px below headline
    let subheadY = headlineY - 20 - subheadRect.height
    let subheadDrawRect = CGRect(
        x: (outputWidth - textMaxWidth) / 2,
        y: subheadY,
        width: textMaxWidth,
        height: subheadRect.height
    )
    
    let subheadParagraph = NSMutableParagraphStyle()
    subheadParagraph.alignment = .center
    let subheadDrawAttrs: [NSAttributedString.Key: Any] = [
        .font: subheadFont,
        .foregroundColor: subheadColor,
        .paragraphStyle: subheadParagraph
    ]
    let subheadDrawString = NSAttributedString(string: info.subhead, attributes: subheadDrawAttrs)
    subheadDrawString.draw(in: subheadDrawRect)
    
    NSGraphicsContext.restoreGraphicsState()
    
    // 7. Create output image
    guard let outputImage = context.makeImage() else {
        print("Error: Could not create output image")
        return false
    }
    
    // 8. Save to file
    let url = URL(fileURLWithPath: outputPath)
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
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

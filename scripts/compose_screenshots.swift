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
import UniformTypeIdentifiers

// MARK: - Constants

let outputWidth: CGFloat = 1320
let outputHeight: CGFloat = 2868

// Device frame sizing (80-84% of canvas width)
let deviceFrameWidthRatio: CGFloat = 0.82
let deviceCornerRadius: CGFloat = 55
let deviceBezelWidth: CGFloat = 14
let deviceBezelColor = NSColor(white: 0.06, alpha: 1.0)
let deviceInnerBorderColor = NSColor(white: 0.18, alpha: 0.5)

// Night Heart gradient colors (top to bottom)
let gradientTop = NSColor(red: 0x12/255.0, green: 0x0A/255.0, blue: 0x24/255.0, alpha: 1.0)
let gradientMid = NSColor(red: 0x1F/255.0, green: 0x0F/255.0, blue: 0x38/255.0, alpha: 1.0)
let gradientBottom = NSColor(red: 0x47/255.0, green: 0x1A/255.0, blue: 0x3D/255.0, alpha: 1.0)

// Pink glow color
let glowColor = NSColor(red: 0xFF/255.0, green: 0x73/255.0, blue: 0x9E/255.0, alpha: 0.3)

// Text colors
let headlineColor = NSColor.white
let subheadColor = NSColor(red: 0xFF/255.0, green: 0x9A/255.0, blue: 0xAD/255.0, alpha: 1.0)

// Typography sizes
let headlineFontSize: CGFloat = 115
let subheadFontSize: CGFloat = 52

// Layout
let topMargin: CGFloat = 140
let textToDeviceGap: CGFloat = 60
let bottomMargin: CGFloat = -40 // Negative allows slight bleed off bottom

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
    
    // Draw from top to bottom (in standard coordinates: high Y to low Y)
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: width / 2, y: height),
        end: CGPoint(x: width / 2, y: 0),
        options: []
    )
}

func drawHeartGlow(context: CGContext, centerX: CGFloat, centerY: CGFloat) {
    let glowRadius: CGFloat = 500
    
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

func drawTextWithNSString(context: CGContext, text: String, font: NSFont, color: NSColor, maxWidth: CGFloat, centerX: CGFloat, topY: CGFloat) -> CGFloat {
    let paragraphStyle = NSMutableParagraphStyle()
    paragraphStyle.alignment = .center
    paragraphStyle.lineBreakMode = .byWordWrapping
    
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: paragraphStyle
    ]
    
    let attributedString = NSAttributedString(string: text, attributes: attributes)
    
    // Calculate bounding rect
    let boundingRect = attributedString.boundingRect(
        with: CGSize(width: maxWidth, height: .greatestFiniteMagnitude),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        context: nil
    )
    
    // Draw using NSStringDrawing (handles coordinate system properly)
    let drawRect = CGRect(
        x: centerX - maxWidth / 2,
        y: topY,
        width: maxWidth,
        height: boundingRect.height
    )
    
    // Save graphics state and use NSGraphicsContext
    NSGraphicsContext.saveGraphicsState()
    let nsContext = NSGraphicsContext(cgContext: context, flipped: true)
    NSGraphicsContext.current = nsContext
    
    attributedString.draw(with: drawRect, options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
    
    NSGraphicsContext.restoreGraphicsState()
    
    return boundingRect.height
}

func drawDeviceFrame(context: CGContext, screenshot: CGImage, deviceRect: CGRect) {
    let outerCornerRadius = deviceCornerRadius + deviceBezelWidth
    
    // Draw shadow first (behind everything)
    context.saveGState()
    let shadowRect = deviceRect.insetBy(dx: -deviceBezelWidth, dy: -deviceBezelWidth)
    let shadowPath = CGPath(roundedRect: shadowRect, cornerWidth: outerCornerRadius, cornerHeight: outerCornerRadius, transform: nil)
    context.setShadow(offset: CGSize(width: 0, height: -25), blur: 50, color: NSColor(white: 0, alpha: 0.5).cgColor)
    context.setFillColor(deviceBezelColor.cgColor)
    context.addPath(shadowPath)
    context.fillPath()
    context.restoreGState()
    
    // Draw bezel (outer frame)
    let bezelRect = deviceRect.insetBy(dx: -deviceBezelWidth, dy: -deviceBezelWidth)
    let bezelPath = CGPath(roundedRect: bezelRect, cornerWidth: outerCornerRadius, cornerHeight: outerCornerRadius, transform: nil)
    context.setFillColor(deviceBezelColor.cgColor)
    context.addPath(bezelPath)
    context.fillPath()
    
    // Draw screenshot inside the frame
    let screenPath = CGPath(roundedRect: deviceRect, cornerWidth: deviceCornerRadius, cornerHeight: deviceCornerRadius, transform: nil)
    context.saveGState()
    context.addPath(screenPath)
    context.clip()
    
    // Flip the image drawing since CGContext has Y going up but we want standard image orientation
    context.translateBy(x: 0, y: deviceRect.maxY + deviceRect.minY)
    context.scaleBy(x: 1, y: -1)
    context.draw(screenshot, in: deviceRect)
    context.restoreGState()
    
    // Draw subtle inner border on the screen
    context.setStrokeColor(deviceInnerBorderColor.cgColor)
    context.setLineWidth(1.5)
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
    
    // CoreGraphics has Y=0 at bottom. We'll work in that coordinate system.
    // "top" of the image visually = high Y values
    // "bottom" of the image visually = low Y values
    
    // 1. Draw gradient background
    createGradientBackground(context: context, width: outputWidth, height: outputHeight)
    
    // 2. Calculate text dimensions
    let textMaxWidth = outputWidth * 0.88
    
    let headlineFont = NSFont(name: "GillSans-SemiBold", size: headlineFontSize) 
        ?? NSFont.boldSystemFont(ofSize: headlineFontSize)
    let subheadFont = NSFont(name: "GillSans", size: subheadFontSize) 
        ?? NSFont.systemFont(ofSize: subheadFontSize)
    
    // Measure text heights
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
    
    // Layout: text at top, device below it, possibly bleeding off bottom
    // Visual top Y (in CG coords) = outputHeight - topMargin
    let textTopY = outputHeight - topMargin - totalTextHeight
    let deviceTopY = textTopY - textToDeviceGap
    let deviceBottomY = deviceTopY - deviceFrameHeight
    
    // Device rect (in CG coordinates, Y is bottom of rect)
    let deviceX = (outputWidth - deviceFrameWidth) / 2
    let deviceRect = CGRect(x: deviceX, y: deviceBottomY, width: deviceFrameWidth, height: deviceFrameHeight)
    
    // 4. Draw pink glow behind device (centered on upper portion of device)
    let glowCenterY = deviceRect.midY + deviceFrameHeight * 0.15
    drawHeartGlow(context: context, centerX: outputWidth / 2, centerY: glowCenterY)
    
    // 5. Draw device with bezel and shadow
    drawDeviceFrame(context: context, screenshot: screenshot, deviceRect: deviceRect)
    
    // 6. Draw text (need to flip for proper text rendering)
    // We'll use a flipped coordinate approach for text
    context.saveGState()
    context.translateBy(x: 0, y: outputHeight)
    context.scaleBy(x: 1, y: -1)
    // Now Y=0 is at TOP, increasing downward (standard "flipped" coordinates)
    
    // In flipped coords: topMargin from top
    let flippedHeadlineY = topMargin
    _ = drawTextWithNSString(
        context: context,
        text: info.headline,
        font: headlineFont,
        color: headlineColor,
        maxWidth: textMaxWidth,
        centerX: outputWidth / 2,
        topY: flippedHeadlineY
    )
    
    let flippedSubheadY = flippedHeadlineY + headlineRect.height + 20
    _ = drawTextWithNSString(
        context: context,
        text: info.subhead,
        font: subheadFont,
        color: subheadColor,
        maxWidth: textMaxWidth,
        centerX: outputWidth / 2,
        topY: flippedSubheadY
    )
    
    context.restoreGState()
    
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

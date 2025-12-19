//
//  ImageResolver.swift
//  HKventure
//
//  Created by Lee Long Kwan on 18/11/2025.
//

import Foundation
import SwiftUI

#if canImport(UIKit)
import UIKit
public typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
public typealias PlatformImage = NSImage
#endif

// MARK: - ImageResolver: load from asset catalog or bundle files.
enum ImageResolver {
    // SwiftUI Image
    static func swiftUIImage(named nameOrPath: String) -> Image? {
        // 1) Asset catalog
        #if canImport(UIKit)
        if let ui = UIImage(named: nameOrPath) {
            return Image(uiImage: ui)
        }
        #elseif canImport(AppKit)
        if let ns = NSImage(named: nameOrPath) {
            return Image(nsImage: ns)
        }
        #endif

        // 2) Bundle resource with explicit extension or subfolder path
        if let img = bundleImage(nameOrPath) {
            #if canImport(UIKit)
            return Image(uiImage: img)
            #elseif canImport(AppKit)
            return Image(nsImage: img)
            #endif
        }

        // 3) Try common extensions if none provided
        if let img = bundleImageGuessingExtensions(nameOrPath) {
            #if canImport(UIKit)
            return Image(uiImage: img)
            #elseif canImport(AppKit)
            return Image(nsImage: img)
            #endif
        }

        return nil
    }

    // Platform image (UIImage/NSImage)
    static func platformImage(named nameOrPath: String) -> PlatformImage? {
        // 1) Asset catalog
        #if canImport(UIKit)
        if let ui = UIImage(named: nameOrPath) { return ui }
        #elseif canImport(AppKit)
        if let ns = NSImage(named: nameOrPath) { return ns }
        #endif

        // 2) Bundle files
        if let img = bundleImage(nameOrPath) { return img }
        if let img = bundleImageGuessingExtensions(nameOrPath) { return img }

        return nil
    }

    // MARK: - Bundle file helpers

    // If string includes an extension (e.g., "Photos/peak_1.jpg"), load exactly that file.
    private static func bundleImage(_ nameOrPath: String) -> PlatformImage? {
        let ns = nameOrPath as NSString
        let base = ns.deletingPathExtension
        let ext  = ns.pathExtension
        guard !base.isEmpty, !ext.isEmpty else { return nil }

        if let url = Bundle.main.url(forResource: base, withExtension: ext) {
            #if canImport(UIKit)
            return UIImage(contentsOfFile: url.path)
            #elseif canImport(AppKit)
            return NSImage(contentsOf: url)
            #endif
        }
        return nil
    }

    // If no extension provided, try common ones.
    private static func bundleImageGuessingExtensions(_ baseName: String) -> PlatformImage? {
        let candidates = ["png", "jpg", "jpeg", "heic", "heif", "webp"]
        for ext in candidates {
            if let url = Bundle.main.url(forResource: baseName, withExtension: ext) {
                #if canImport(UIKit)
                if let img = UIImage(contentsOfFile: url.path) { return img }
                #elseif canImport(AppKit)
                if let img = NSImage(contentsOf: url) { return img }
                #endif
            }
        }
        return nil
    }
}

// MARK: - SwiftUI convenience view using ImageResolver with placeholder.
struct BundleImage: View {
    let filename: String
    var contentMode: ContentMode = .fill

    var body: some View {
        Group {
            if let img = ImageResolver.swiftUIImage(named: filename) {
                img
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .clipped()
            } else {
                ZStack {
                    Rectangle().fill(Color.gray.opacity(0.15))
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
                .aspectRatio(4/3, contentMode: .fit)
            }
        }
    }
}

// MARK: - Convenience for primary photo filename
extension Attraction {
    var primaryPhotoFilename: String? {
        photos.first?.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

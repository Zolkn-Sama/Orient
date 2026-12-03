// Découpe les poses de Max (colonne de gauche de RelaxMax.png) en PNG individuels.
// Usage : swift scripts/extract-max.swift RelaxMax.png <dossier-sortie>
import AppKit

let args = CommandLine.arguments
guard args.count == 3,
      let source = NSImage(contentsOfFile: args[1]),
      let cg = source.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    print("Usage : swift extract-max.swift RelaxMax.png <dossier>"); exit(1)
}
let outDir = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let width = cg.width, height = cg.height
var pixels = [UInt8](repeating: 0, count: width * height * 4)
let ctx = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))

// Pixel « ourson » : opaque et nettement coloré (marron/orangé), pas blanc ni gris ni violet de la bordure.
func isBear(_ x: Int, _ y: Int) -> Bool {
    let i = (y * width + x) * 4
    let r = Int(pixels[i]), g = Int(pixels[i + 1]), b = Int(pixels[i + 2]), a = Int(pixels[i + 3])
    return a > 200 && r > g + 15 && g > b && r > 90
}

// Colonne de gauche : les oursons sont dans les ~14 % de gauche de la planche.
let xMax = Int(Double(width) * 0.14)
var rowHas = [Bool](repeating: false, count: height)
for y in 0..<height {
    var count = 0
    for x in stride(from: 0, to: xMax, by: 2) where isBear(x, y) { count += 1 }
    rowHas[y] = count > 3
}

// Regroupe les lignes en bandes (une par ourson).
var bands: [(Int, Int)] = []
var start: Int?
var gap = 0
for y in 0..<height {
    if rowHas[y] {
        if start == nil { start = y }
        gap = 0
    } else if let s = start {
        gap += 1
        if gap > 40 { bands.append((s, y - gap)); start = nil; gap = 0 }
    }
}
if let s = start { bands.append((s, height - 1)) }
bands = bands.filter { $0.1 - $0.0 > 150 }

for (index, band) in bands.enumerated() {
    var minX = xMax, maxX = 0
    for y in band.0...band.1 {
        for x in 0..<xMax where isBear(x, y) {
            minX = min(minX, x); maxX = max(maxX, x)
        }
    }
    let pad = 8
    // Les coordonnées du buffer sont inversées verticalement par rapport à CGImage.cropping.
    let rect = CGRect(x: max(0, minX - pad), y: max(0, band.0 - pad),
                      width: min(width, maxX + pad) - max(0, minX - pad),
                      height: min(height, band.1 + pad) - max(0, band.0 - pad))
    let flipped = CGRect(x: rect.minX, y: CGFloat(height) - rect.maxY, width: rect.width, height: rect.height)
    guard let cropped = cg.cropping(to: flipped) else { continue }

    // Réduit à 512 px max pour alléger l'app.
    let scale = min(1, 512 / max(rect.width, rect.height))
    let w = Int(rect.width * scale), h = Int(rect.height * scale)
    let out = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    out.interpolationQuality = .high
    out.draw(cropped, in: CGRect(x: 0, y: 0, width: w, height: h))
    let rep = NSBitmapImageRep(cgImage: out.makeImage()!)
    // Ordre d'extraction → pose (la 6e est un doublon de la 1re).
    let names = ["max-hello", "max-neutral", "max-worried", "max-sad", "max-relax"]
    guard index < names.count else { continue }
    let url = outDir.appending(path: "\(names[index]).png")
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    print("\(names[index]).png  \(w)×\(h)")
}
print("\(bands.count) pose(s) extraite(s)")

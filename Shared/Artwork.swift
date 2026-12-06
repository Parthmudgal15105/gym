import SwiftUI
import ImageIO

/// Crops the bundled exercise illustration atlases (the same artwork the web app used).
enum Artwork {
    enum Sheet: String { case movement, press }
    struct Cell: Hashable { var sheet: Sheet; var index: Int }

    static let partCell: [BodyPart: Int] = [.chest: 0, .back: 2, .tricep: 6, .bicep: 4, .legs: 7, .shoulders: 10, .abs: 14]

    static func cell(name: String, part: BodyPart?, representative: Bool = false) -> Cell {
        let n = name.lowercased()
        func has(_ pattern: String) -> Bool { n.range(of: pattern, options: .regularExpression) != nil }
        if has("incline.*barbell|barbell.*incline") { return Cell(sheet: .press, index: 0) }
        if has("barbell.*(bench|chest)|flat.*barbell") { return Cell(sheet: .press, index: 1) }
        if has("smith.*shoulder|shoulder.*smith") { return Cell(sheet: .press, index: 2) }
        if has("hanging.*leg") { return Cell(sheet: .press, index: 3) }
        let matches: [(String, Int)] = [
            ("hammer", 5), ("curl", 4), ("pushdown", 6), ("romanian|deadlift", 8), ("squat", 7), ("leg extension", 9),
            ("lateral raise", 11), ("reverse pec|rear.*fly", 12), ("face pull", 13), ("pulldown", 2), ("row", 1),
            ("chest fly|pec deck", 3), ("dumbbell.*(chest|bench)|(chest|bench).*dumbbell", 0),
            ("shoulder press|overhead.*dumbbell", 10), ("knee raise", 14),
        ]
        if !n.isEmpty, let hit = matches.first(where: { has($0.0) }) { return Cell(sheet: .movement, index: hit.1) }
        if representative, let part, let i = partCell[part] { return Cell(sheet: .movement, index: i) }
        return Cell(sheet: .movement, index: 15)
    }

    private static var sheets: [Sheet: CGImage] = [:]
    private static var cache: [Cell: CGImage] = [:]
    private static let lock = NSLock()

    static func image(_ cell: Cell) -> CGImage? {
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[cell] { return hit }
        if sheets[cell.sheet] == nil,
           let url = Bundle.main.url(forResource: "\(cell.sheet.rawValue)-atlas-v1", withExtension: "png"),
           let src = CGImageSourceCreateWithURL(url as CFURL, nil),
           let img = CGImageSourceCreateImageAtIndex(src, 0, nil) {
            sheets[cell.sheet] = img
        }
        guard let sheet = sheets[cell.sheet] else { return nil }
        let grid = cell.sheet == .press ? 2 : 4
        let xs: [CGFloat] = grid == 2 ? [0, 627, 1254] : [0, 313, 627, 940, 1254]
        let ys: [CGFloat] = grid == 2 ? [0, 550, 1254] : [0, 313, 627, 917, 1254]
        let col = cell.index % grid, row = cell.index / grid
        let rect = CGRect(x: xs[col] + 2, y: ys[row] + 2, width: xs[col + 1] - xs[col] - 4, height: ys[row + 1] - ys[row] - 4)
        let cropped = sheet.cropping(to: rect)
        cache[cell] = cropped
        return cropped
    }
}

/// A decorative exercise illustration, filled into a rounded square (`object-fit: cover`).
struct ExerciseArt: View {
    var name: String = ""
    var part: BodyPart? = nil
    var representative = false
    var size: CGFloat? = 100
    var radius: CGFloat = 12

    var body: some View {
        let cell = Artwork.cell(name: name, part: part, representative: representative)
        Color(hex: 0x232325)
            .overlay {
                if let img = Artwork.image(cell) {
                    Image(decorative: img, scale: 1).resizable().scaledToFill()
                }
            }
            .frame(width: size, height: size)
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}

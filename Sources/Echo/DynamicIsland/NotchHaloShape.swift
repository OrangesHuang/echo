import SwiftUI
import AppKit

struct NotchGeometry {
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    let hasNotch: Bool

    static func from(screen: NSScreen?) -> NotchGeometry {
        guard let screen else {
            return NotchGeometry(width: 230, height: 32, cornerRadius: 10, hasNotch: false)
        }
        let left = screen.auxiliaryTopLeftArea?.width ?? 0
        let right = screen.auxiliaryTopRightArea?.width ?? 0
        let safeTop = screen.safeAreaInsets.top
        let hasNotch = (left > 0 && right > 0) && safeTop > 0
        let width = hasNotch ? screen.frame.width - left - right : 230
        let height = hasNotch ? max(safeTop, 32) : 32
        let cornerRadius = hasNotch ? height * 0.3 : 0
        return NotchGeometry(width: width, height: height, cornerRadius: cornerRadius, hasNotch: hasNotch)
    }
}

struct NotchHaloShape: Shape {
    let cornerRadius: CGFloat
    var hasNotch: Bool = true
    var earExtension: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if !hasNotch {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            return path
        }
        let ear = earExtension
        let bottomOvershoot: CGFloat = 1
        let top = rect.minY
        let bottom = rect.maxY + bottomOvershoot
        let rightNudge: CGFloat = 2
        let wallL = rect.minX + ear
        let wallR = rect.maxX - ear + rightNudge
        let r = max(0, min(cornerRadius, (wallR - wallL) / 2, (bottom - top) / 2))

        path.move(to: CGPoint(x: wallL, y: top))
        path.addLine(to: CGPoint(x: wallL, y: bottom - r))
        path.addQuadCurve(to: CGPoint(x: wallL + r, y: bottom), control: CGPoint(x: wallL, y: bottom))
        path.addLine(to: CGPoint(x: wallR - r, y: bottom))
        path.addQuadCurve(to: CGPoint(x: wallR, y: bottom - r), control: CGPoint(x: wallR, y: bottom))
        path.addLine(to: CGPoint(x: wallR, y: top))
        return path
    }
}

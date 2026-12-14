import Foundation

// From an AR capture (camera intrinsics + pose + the detected wall plane) to an exact mapping
// between photo pixels and wall millimetres — no reference object needed. Same idea as Apple's
// Measure app: ARKit tracks the camera in metres; the wall plane is found by plane detection
// (and refined by LiDAR depth where the phone has it).

public struct Vec3: Equatable, Sendable {
    public var x: Double, y: Double, z: Double
    public init(_ x: Double, _ y: Double, _ z: Double) { self.x = x; self.y = y; self.z = z }
    public static func + (a: Vec3, b: Vec3) -> Vec3 { Vec3(a.x + b.x, a.y + b.y, a.z + b.z) }
    public static func - (a: Vec3, b: Vec3) -> Vec3 { Vec3(a.x - b.x, a.y - b.y, a.z - b.z) }
    public static func * (a: Vec3, k: Double) -> Vec3 { Vec3(a.x * k, a.y * k, a.z * k) }
    public func dot(_ b: Vec3) -> Double { x * b.x + y * b.y + z * b.z }
    public func cross(_ b: Vec3) -> Vec3 { Vec3(y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x) }
    public var length: Double { sqrt(dot(self)) }
    public var normalized: Vec3 { self * (1 / length) }
}

/// A rigid transform: rotation columns (the frame's x, y, z axes in world space) + translation.
public struct Pose: Sendable {
    public var x: Vec3, y: Vec3, z: Vec3, t: Vec3
    public init(x: Vec3, y: Vec3, z: Vec3, t: Vec3) { self.x = x; self.y = y; self.z = z; self.t = t }
    /// From a column-major 4×4 (ARKit's simd_float4x4 columns, flattened).
    public init(columnMajor m: [Double]) {
        x = Vec3(m[0], m[1], m[2]); y = Vec3(m[4], m[5], m[6]); z = Vec3(m[8], m[9], m[10]); t = Vec3(m[12], m[13], m[14])
    }
}

/// Pinhole intrinsics in pixels of the captured image.
public struct Intrinsics: Sendable {
    public var fx: Double, fy: Double, cx: Double, cy: Double
    public init(fx: Double, fy: Double, cx: Double, cy: Double) { self.fx = fx; self.fy = fy; self.cx = cx; self.cy = cy }
}

/// The wall as a 2D coordinate system in millimetres: origin on the wall, +x to the viewer's right,
/// +y straight down (gravity).
public struct WallPlane: Sendable {
    public var origin: Vec3
    public var right: Vec3
    public var down: Vec3
    public var normal: Vec3 // towards the camera

    public func point(_ p: Pt) -> Vec3 { origin + right * (p.x / 1000) + down * (p.y / 1000) }
}

public enum WallCapture {
    /// Build the wall frame from a detected plane (any point + normal) and the camera position.
    /// World +y is up (ARKit's gravity-aligned world).
    public static func wallPlane(point: Vec3, normal n0: Vec3, camera: Vec3) -> WallPlane {
        var n = n0.normalized
        if n.dot(camera - point) < 0 { n = n * -1 }
        let worldDown = Vec3(0, -1, 0)
        let down = (worldDown - n * worldDown.dot(n)).normalized // vertical within the wall
        let right = (n * -1).cross(Vec3(0, 1, 0)) // viewer looks along -n; right = forward × up
        let rightInPlane = (right - n * right.dot(n) - down * right.dot(down)).normalized
        return WallPlane(origin: point, right: rightInPlane, down: down, normal: n)
    }

    /// Homography: wall mm → image px (ARKit camera: x right, y up, looking along −z).
    public static func wallToImage(_ wall: WallPlane, camera: Pose, intrinsics k: Intrinsics) -> Mat3 {
        // Express a world vector in camera axes, then convert to a y-down, z-forward camera.
        func cam(_ v: Vec3) -> Vec3 { Vec3(v.dot(camera.x), -v.dot(camera.y), -v.dot(camera.z)) }
        let r1 = cam(wall.right) * 0.001, r2 = cam(wall.down) * 0.001, t = cam(wall.origin - camera.t)
        let K: Mat3 = [k.fx, 0, k.cx, 0, k.fy, k.cy, 0, 0, 1]
        let Rt: Mat3 = [r1.x, r2.x, t.x, r1.y, r2.y, t.y, r1.z, r2.z, t.z]
        return M3.mul(K, Rt)
    }

    /// Image px → wall mm.
    public static func imageToWall(_ wall: WallPlane, camera: Pose, intrinsics k: Intrinsics) -> Mat3? {
        M3.invert(wallToImage(wall, camera: camera, intrinsics: k))
    }

    /// The floor's height on the wall (wall y in mm) from a horizontal floor plane at world height `floorY`.
    public static func floorLineY(_ wall: WallPlane, floorWorldY: Double) -> Mm? {
        guard abs(wall.down.y) > 1e-6 else { return nil }
        return (floorWorldY - wall.origin.y) / wall.down.y * 1000
    }

    public struct Rectified: Sendable {
        /// Source image px → output px (for the warp).
        public var homography: Mat3
        public var width: Int, height: Int
        /// Output pixels per mm (uniform, exact).
        public var pxPerMm: Double
        /// Wall mm of the output's top-left pixel.
        public var originMm: Pt
    }

    /// Plan a face-on image of the wall covering the photo, keeping roughly its pixel count.
    /// Nil if part of the photo isn't on the wall plane (e.g. looking past its edge at a steep angle).
    public static func rectify(imageToWall H: Mat3, width w: Double, height h: Double, maxGrowth: Double = 1.6) -> Rectified? {
        let corners = [Pt(0, 0), Pt(w, 0), Pt(w, h), Pt(0, h)]
        for c in corners where H[6] * c.x + H[7] * c.y + H[8] <= 0 { return nil }
        let mm = corners.map { M3.apply(H, $0) }
        let x0 = mm.map(\.x).min()!, x1 = mm.map(\.x).max()!, y0 = mm.map(\.y).min()!, y1 = mm.map(\.y).max()!
        let areaMm = (x1 - x0) * (y1 - y0)
        guard areaMm > 0, areaMm.isFinite else { return nil }
        let k = sqrt(w * h / areaMm)
        let ow = Int(((x1 - x0) * k).rounded(.up)), oh = Int(((y1 - y0) * k).rounded(.up))
        guard Double(ow * oh) <= w * h * maxGrowth * maxGrowth else { return nil }
        let toOut = M3.mul(M3.mul(M3.scaling(k), M3.translation(-x0, -y0)), H)
        return Rectified(homography: toOut, width: ow, height: oh, pxPerMm: k, originMm: Pt(x0, y0))
    }
}

import Foundation
import Testing
@testable import HangPlanCore

struct WallCaptureTests {
    /// A camera at `pos` looking at `target`, world up +y (ARKit convention: looks along −z).
    func camera(at pos: Vec3, lookingAt target: Vec3, roll: Double = 0) -> Pose {
        let back = (pos - target).normalized // camera +z points backwards
        var right = Vec3(0, 1, 0).cross(back).normalized
        var up = back.cross(right)
        if roll != 0 {
            let c = cos(roll), s = sin(roll)
            (right, up) = (right * c + up * s, up * c - right * s)
        }
        return Pose(x: right, y: up, z: back, t: pos)
    }

    let k = Intrinsics(fx: 1500, fy: 1500, cx: 960, cy: 720)

    /// Wall: the plane z = 0, facing +z. A point (x right, y down, mm) on it in world metres.
    func onWall(_ p: Pt) -> Vec3 { Vec3(p.x / 1000, 1.5 - p.y / 1000, 0) }

    @Test func roundTripsWallPointsThroughAnAngledCamera() throws {
        // 2.2 m away, 25° to the left, slightly below eye level and rolled 3°.
        let target = Vec3(0, 1.4, 0)
        let cam = camera(at: Vec3(-0.93, 1.3, 2.0), lookingAt: target, roll: 3 * .pi / 180)
        let wall = WallCapture.wallPlane(point: Vec3(0, 1.5, 0), normal: Vec3(0, 0, -1), camera: cam.t)
        #expect(close(wall.normal.z, 1)) // flipped to face the camera
        #expect(close(wall.down.y, -1) && close(wall.right.x, 1))

        let toImg = WallCapture.wallToImage(wall, camera: cam, intrinsics: k)
        let toWall = try #require(WallCapture.imageToWall(wall, camera: cam, intrinsics: k))
        for p in [Pt(0, 0), Pt(914.4, 0), Pt(914.4, 2032), Pt(-500, 300)] {
            let img = M3.apply(toImg, p)
            // Independently project the 3D point with the pinhole model.
            let w = onWall(p) - cam.t
            let xc = w.dot(cam.x), yc = w.dot(cam.y), zc = w.dot(cam.z)
            #expect(abs(img.x - (k.fx * xc / -zc + k.cx)) < 1e-6)
            #expect(abs(img.y - (k.fy * -yc / -zc + k.cy)) < 1e-6)
            let back = M3.apply(toWall, img)
            #expect(abs(back.x - p.x) < 1e-6 && abs(back.y - p.y) < 1e-6)
        }
    }

    @Test func measuresADoorExactlyWithNoReference() throws {
        let cam = camera(at: Vec3(0.6, 1.45, 2.4), lookingAt: Vec3(0.2, 1.2, 0))
        let wall = WallCapture.wallPlane(point: Vec3(0, 1.5, 0), normal: Vec3(0, 0, 1), camera: cam.t)
        let toImg = WallCapture.wallToImage(wall, camera: cam, intrinsics: k)
        let toWall = try #require(WallCapture.imageToWall(wall, camera: cam, intrinsics: k))
        // A 36 × 80 in door seen in the photo: measure it from its image corners.
        let door = [Pt(0, -530.8), Pt(914.4, -530.8), Pt(914.4, 1501.2), Pt(0, 1501.2)].map { M3.apply(toImg, $0) }
        let m = Quads.measure(door, .homography(toWall))
        #expect(abs(m.widthMm - 914.4) < 1e-6 && abs(m.heightMm - 2032) < 1e-6)
    }

    @Test func floorLine() {
        let cam = camera(at: Vec3(0, 1.4, 2.5), lookingAt: Vec3(0, 1.2, 0))
        let wall = WallCapture.wallPlane(point: Vec3(0, 1.5, 0), normal: Vec3(0, 0, 1), camera: cam.t)
        // Floor at world y = 0 → 1.5 m below the wall origin.
        #expect(abs(WallCapture.floorLineY(wall, floorWorldY: 0)! - 1500) < 1e-9)
    }

    @Test func rectifiedImageHasUniformExactScale() throws {
        let cam = camera(at: Vec3(-0.8, 1.3, 2.2), lookingAt: Vec3(0, 1.3, 0))
        let wall = WallCapture.wallPlane(point: Vec3(0, 1.5, 0), normal: Vec3(0, 0, 1), camera: cam.t)
        let toImg = WallCapture.wallToImage(wall, camera: cam, intrinsics: k)
        let toWall = try #require(WallCapture.imageToWall(wall, camera: cam, intrinsics: k))
        let r = try #require(WallCapture.rectify(imageToWall: toWall, width: 1920, height: 1440))
        // A 1 m × 0.5 m rectangle on the wall comes out axis-aligned at exactly pxPerMm.
        let rect = [Pt(0, 200), Pt(1000, 200), Pt(1000, 700), Pt(0, 700)].map { M3.apply(r.homography, M3.apply(toImg, $0)) }
        #expect(abs(rect[1].x - rect[0].x - 1000 * r.pxPerMm) < 1e-6)
        #expect(abs(rect[3].y - rect[0].y - 500 * r.pxPerMm) < 1e-6)
        #expect(abs(rect[1].y - rect[0].y) < 1e-6 && abs(rect[3].x - rect[0].x) < 1e-6)
        #expect(Double(r.width * r.height) <= 1920 * 1440 * 1.05)
    }

    @Test func columnMajorPose() {
        let p = Pose(columnMajor: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0.5, 1.2, 2, 1])
        #expect(p.t == Vec3(0.5, 1.2, 2) && p.x == Vec3(1, 0, 0))
    }
}

// Run from this directory with `swift Icon.swift`. No application window is needed.
// Draw in 1024-point coordinates, with (0,0) in the top left.
import Foundation
import CoreGraphics
import ImageIO

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
typealias P = CGPoint
typealias C = CGColor
func color(_ hex: Int, _ alpha: CGFloat = 1) -> C {
    C(colorSpace: rgb, components: [CGFloat((hex >> 16) & 255)/255,
        CGFloat((hex >> 8) & 255)/255, CGFloat(hex & 255)/255, alpha])!
}

extension CGMutablePath {
    func m(_ x: CGFloat, _ y: CGFloat) { move(to: P(x:x, y:y)) }
    func l(_ x: CGFloat, _ y: CGFloat) { addLine(to: P(x:x,y:y)) }
    func c(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        addCurve(to: P(x:x, y:y), control1: P(x:x1, y:y1), control2: P(x:x2, y:y2))
    }
}
extension CGContext {
    func paint(_ path: CGPath, _ ink: C) {
        setFillColor(ink)
        addPath(path)
        fillPath()
    }
    func line(_ path: CGPath, _ ink: C, _ width: CGFloat) {
        setStrokeColor(ink); setLineWidth(width)
        addPath(path); strokePath()
    }
    func linear(_ colors: [C], _ from: P, _ to: P) {
        let grad = CGGradient(colorsSpace: rgb, colors: colors as CFArray, locations: nil)!
        drawLinearGradient(grad, start: from, end: to, options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
    }
    func glow(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ h: Int, _ a: CGFloat) {
        saveGState()
        translateBy(x:x, y:y)
        scaleBy(x:rx, y:ry)
        let grad = CGGradient(colorsSpace: rgb, colors: [color(h,a), color(h,a*0.28), color(h,0)] as CFArray, locations: nil)!
        drawRadialGradient(grad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        restoreGState()
    }
    func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: C) {
        setFillColor(ink)
        fillEllipse(in: CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
    }
}
func tile() -> CGPath {
    // Continuous-curvature corners.
    let p = CGMutablePath()
    p.m(512,100)
    p.c(718,100,782,92,851,147)
    p.c(936,215,924,318,924,512)
    p.c(924,718,932,782,877,851)
    p.c(809,936,706,924,512,924)
    p.c(306,924,242,932,173,877)
    p.c(88,809,100,706,100,512)
    p.c(100,306,92,242,147,173)
    p.c(215,88,318,100,512,100)
    p.closeSubpath()
    return p
}

// Sketch at the largest icon size. Each resolution is rasterized separately.
func path(_ draw: (CGMutablePath) -> Void) -> CGPath {
    let p = CGMutablePath()
    draw(p)
    return p
}
func polygon(_ a: CGFloat...) -> CGPath {
    path { p in
        p.m(a[0],a[1])
        for i in stride(from:2, to:a.count, by:2) { p.l(a[i],a[i+1]) }
    }
}

func draw(_ g: CGContext, size: Int) {
    func fill(_ h: Int, _ p: CGPath, _ a: CGFloat = 1) { g.paint(p,color(h,a)) }
    func edge(_ h: Int, _ w: CGFloat, _ p: CGPath, _ a: CGFloat = 1) { g.line(p,color(h,a),w) }
    func gradient(_ p: CGPath, _ h: [Int], _ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat) {
        g.saveGState(); g.addPath(p); g.clip()
        g.linear(h.map { color($0) }, P(x:x,y:y),P(x:u,y:v)); g.restoreGState()
    }
    var seed = UInt32(71235)
    func rand() -> CGFloat {
        seed = seed &* 1664525 &+ 1013904223
        return CGFloat(seed >> 8) / 16777216
    }
    let shape = tile()
    let scale = CGFloat(size)/1024
    let detailed = size >= 128
    g.saveGState()
    g.setShadow(offset: CGSize(width:0,height:-11*scale),blur:24*scale,color:color(0x06132B,0.38))
    fill(0x091934,shape)
    g.restoreGState()
    g.saveGState()
    g.addPath(shape)
    g.clip()
    g.setLineCap(.round)
    g.setLineJoin(.round)

    func oval(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x:x-a,y:y-b,width:2*a,height:2*b),transform:nil)
    }
    func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ r: CGFloat) -> CGPath {
        CGPath(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerWidth:r,cornerHeight:r,transform:nil)
    }
    func shine(_ p:CGPath, _ ink:Int, _ blur:CGFloat, _ opacity:CGFloat) {
        g.saveGState()
        g.setShadow(offset: .zero,blur:blur*scale,color:color(ink,opacity))
        fill(ink,p,opacity)
        g.restoreGState()
    }
    // Early light filtered through the canopy.
    g.linear([color(0x032E3A),color(0x135655),color(0x163E35),color(0x09252E)],
             P(x:284,y:97),P(x:534,y:918))
    g.glow(345,280,370,432,0x85FF91,0.55)
    g.glow(628,720,367,296,0x397E34,0.58)
    g.glow(486,842,370,88,0x020E1A,0.98)
    if detailed {
        for _ in 0..<78 {
            let x=rand()*837+97,y=rand()*867+91,r=rand()*rand()*43
            g.dot(x,y,r,color(0xBFFF8E,rand()*0.105))
            if r<9 {g.glow(x,y,19,19,0xD8FF8F,0.5)}
        }
    }
    func spark(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
        g.saveGState();g.translateBy(x:x,y:y)
        g.glow(0,0,r*3,r*3,0xE7FC76,0.65)
        fill(0xF4FFAD,polygon(0,-r,r*0.2,-r*0.19,r*0.66,0,r*0.2,r*0.19,0,r,-r*0.2,r*0.19,-r*0.66,0,-r*0.2,-r*0.19))
        g.restoreGState()
    }
    // Hand-blown vessel and a fitted cork.
    let jar=path {p in
        p.m(374,208);p.l(374,291)
        p.c(180,383,118,623,276,800)
        p.c(349,881,675,881,748,800)
        p.c(906,623,844,383,650,291)
        p.l(650,208);p.closeSubpath()
    }
    g.saveGState()
    g.setShadow(offset:CGSize(width:0,height:-10*scale),blur:22*scale,color:color(0x010F10,0.86))
    fill(0x135E57,jar)
    g.restoreGState()
    g.saveGState();g.addPath(jar);g.clip()
    g.linear([color(0x63CDA9),color(0x018276),color(0x053C43),color(0x061E2B)],P(x:340,y:269),P(x:541,y:818))
    g.glow(461,407,354,275,0xB7FF84,0.78)
    g.glow(810,504,140,264,0x56D886,0.56)
    g.glow(177,642,138,255,0x82FFD1,0.41)
    for a:[CGFloat] in [[421,448,155,228],[507,615,363,478],[621,659,457,605]] {
        fill(0xC8FFB4,polygon(a[0],254,a[1],254,a[3],723,a[2],723),0.12)
    }
    for _ in 0..<70 {
        let x=211+rand()*595,y=294+rand()*389
        g.dot(x,y,rand()*2.9+0.8,color(0xDEFF95,rand()*0.8))
    }
    // Soil layers and ochre gravel.
    let mound=path {p in
        p.m(153,646);p.c(294,542,331,631,441,654)
        p.c(607,687,688,525,853,609);p.l(860,927);p.l(152,927)
    }
    gradient(mound,[0x689A3F,0x2B5F2C,0x472822,0x150F16],406,601,406,821)
    fill(0x4C2B21,path {p in p.m(158,718);p.c(295,645,465,812,637,713);p.c(696,679,811,714,846,702);p.l(855,814);p.l(166,829)})
    fill(0x2B161F,path {p in p.m(166,753);p.c(319,669,456,868,685,734);p.c(744,696,775,750,841,745);p.l(855,870);p.l(137,880)})
    if detailed {
        for _ in 0..<82 {
            let x=256+rand()*534,y=729+rand()*111
            fill(rand()<0.58 ? 0xD58F44:0x965534,oval(x,y,rand()*13+4,rand()*6+2),0.3+rand()*0.57)
        }
    }
    // Each leaf has two faces and a gently arcing midrib.
    func leaf(_ x:CGFloat,_ y:CGFloat,_ length:CGFloat,_ angle:CGFloat,_ far:Bool=false) {
        g.saveGState()
        g.translateBy(x:x,y:y); g.rotate(by:angle);g.scaleBy(x:length/200,y:length/200)
        let blade=path {p in p.m(0,0);p.c(-73,-95,-40,-148,23,-200);p.c(59,-143,92,-69,0,0)}
        let half=path {p in p.m(0,0);p.c(22,-65,-3,-111,23,-200);p.c(59,-143,92,-69,0,0)}
        gradient(blade,far ? [0x85D97A,0x1C9158,0x073E3D]:[0xD4FC6A,0x73CD37,0x158747],13,-202,0,0)
        gradient(half,far ? [0x3DB164,0x06754D,0x064336]:[0x8CDB46,0x31A443,0x096046],13,-202,0,0)
        edge(far ? 0xCCFF87 : 0xF4F898,4,path{p in p.m(0,0);p.c(22,-65,-3,-111,23,-200)},0.86)
        if detailed {
            for i in 0..<3 {
                let n=CGFloat(i)
                let y0 = 69+n*32
                edge(0xEFFF9A,1.6,path{p in p.m(11,-y0);p.c(24,-y0-3,37,-y0-12,40-n*3,-y0-26)},0.67)
                edge(0xEFFF9A,1.6,path{p in p.m(10,-y0+10);p.c(-2,-y0+6,-14,-y0-12,-20+n*6,-y0-23)},0.67)
            }
        }
        g.restoreGState()
    }
    leaf(371,623,175,-0.82,true)
    leaf(400,610,202,-0.39,true)
    leaf(417,654,166,-1.36)
    leaf(625,651,187,0.58)
    leaf(597,662,206,0.31,true)
    leaf(610,631,174,1.11,true)
    for _ in 0..<40 {
        let x=211+rand()*579
        let y=622+20*cos((x-481)/81)
        g.dot(x,y,rand()*39+14,color(0x388D3A))
    }
    // Warm underside of a yellow waxcap. The radial gills fade into the stem.
    func mushroom(_ x:CGFloat,_ y:CGFloat,_ amount:CGFloat,_ angle:CGFloat) {
        g.saveGState(); g.translateBy(x:x,y:y);g.rotate(by:angle);g.scaleBy(x:amount,y:amount)
        g.glow(-4,-150,264,222,0xFFB707,0.72)
        let gills=oval(0,-174,148,54)
        gradient(gills,[0xB74115,0xDE5310,0xFFE478],-1,-191,-2,-119)
        edge(0xFFEA81,6,gills)
        if detailed {
            g.saveGState();g.addPath(gills);g.clip()
            for i in -7...7 {
                let x0=CGFloat(i)*22
                edge(0xFFEC99,3.6,path{p in p.m(x0*0.2,-186);p.c(x0*0.72,-171,x0,-154,x0,-111)},0.75)
            }
            g.restoreGState()
        }
        let stem=path {p in
            p.m(-46,5); p.c(-74,-43,-4,-113,-39,-164)
            p.c(-31,-176,35,-174,46,-166)
            p.c(11,-134,74,-53,51,6);p.closeSubpath()
        }
        gradient(stem,[0xE59437,0xFFFFB2,0xFFF2A8,0xCE7225],-53,-94,58,-88)
        let ring=path {p in p.m(-36,-131);p.c(-51,-99,-66,-120,-50,-106);p.c(-31,-91,15,-116,46,-99);p.c(57,-97,54,-109,28,-132)}
        gradient(ring,[0xE7972D,0xFFEF69,0xFFFBAD],0,-133,0,-99)
        edge(0xFFFFD1,4,ring,0.73)
        let cap=path {p in
            p.m(-161,-151);p.c(-185,-166,-145,-229,-87,-275)
            p.c(-26,-323,55,-300,98,-257)
            p.c(126,-227,170,-166,156,-152)
            p.c(138,-134,79,-174,8,-160)
            p.c(-49,-149,-121,-129,-161,-151)
        }
        gradient(cap,[0xFFFFA1,0xFFD82B,0xFF9611,0xEC5611],-50,-286,-6,-155)
        edge(0xFFFA95,8,cap)
        g.saveGState();g.addPath(cap);g.clip()
        g.glow(-70,-253,122,71,0xFFFFB5,0.97)
        for a:[CGFloat] in [[-109,-211,16,10],[-57,-265,25,11],[-61,-197,8,6],[-25,-231,14,11],[16,-254,21,12],[73,-231,13,9],[78,-190,23,14],[126,-173,9,5],[4,-195,18,10],[-130,-172,14,8]] {
            fill(0xFFF6AA,oval(a[0],a[1],a[2],a[3]),0.92)
        }
        g.restoreGState();g.restoreGState()
    }
    mushroom(500,664,1.13,0.13)
    mushroom(613,669,0.55,0.39)
    for _ in 0..<39 {
        let x=225+rand()*573
        let y=660+22*cos((x-465)/66)
        let r=30+rand()*29
        gradient(oval(x,y,r,r*0.71),[0xB6E63E,0x579927,0x00462E],x-3,y-r*0.75,x,y+r*0.64)
    }
    leaf(396,695,118,-1.14)
    leaf(398,698,108,-0.29)
    leaf(404,698,82,0.75)
    leaf(642,668,97,1.2)
    leaf(627,682,61,-0.05)
    if detailed {
        for _ in 0..<84 {
            let x=236+rand()*555,y=661+26*cos((x-458)/56)+rand()*32
            g.dot(x,y,rand()*4.3+1.1,color(0xDAFE7E,0.58+rand()*0.42))
        }
    }
    // Condensation catches the light along the lower edge of the glass.
    for a:[CGFloat] in [[327,637,18],[353,648,9],[665,633,12],[728,514,15],[734,550,7],[317,432,14],[257,533,13],[376,388,7]] {
        let x=a[0],y=a[1],r=a[2]
        let d=oval(x,y,r,r*1.09)
        gradient(d,[0x155650,0x53E09D,0xEEFFBC],x,y-r,x,y+r)
        edge(0xDCFFCF,2.7,d,0.62)
        g.dot(x-r*0.23,y-r*0.34,r*0.29,color(0xF4FFFF))
    }
    g.glow(196,507,83,241,0xD6FFF7,0.76)
    g.glow(843,596,116,203,0xAFFED4,0.54)
    g.glow(540,861,326,64,0x4AE9C6,0.28)
    g.restoreGState()
    edge(0x81CEB3,14,jar)
    edge(0xDFFFF2,5,jar)
    edge(0xE7FFF7,20,path{p in p.m(367,335);p.c(291,388,253,457,244,534)},0.87)
    edge(0xF0FFEA,13,path{p in p.m(243,572);p.c(241,599,249,641,261,672)},0.69)
    edge(0xF8FFCE,8,path{p in p.m(684,349);p.c(785,423,811,594,758,699)},0.63)
    edge(0xFDFFDE,11,path{p in p.m(305,790);p.c(353,828,494,839,587,822)},0.59)
    // Cork, open pores and a thick rolled glass lip.
    let cork=path {p in
        p.m(381,176);p.c(382,146,640,145,643,176);p.l(630,266);p.c(555,281,460,274,398,269);p.closeSubpath()
    }
    gradient(cork,[0xBC6127,0xF7BE71,0xBA5E25,0x883F17],379,209,645,226)
    g.saveGState();g.addPath(cork);g.clip()
    if detailed {
        for _ in 0..<85 {
            let x=381+rand()*253,y=185+rand()*78,r=rand()*4+1
            fill(0x893212,oval(x,y,r,r*0.57),0.6)
        }
    }
    g.restoreGState()
    gradient(oval(512,176,131,22),[0xFFE6A2,0xF5953A],499,161,504,206)
    edge(0xFFE284,4,oval(512,176,131,22))
    let lip=box(345,228,334,53,24)
    gradient(lip,[0xD6FFD5,0x388055,0x765730,0x317E58,0xAFFFD8],345,231,674,261)
    edge(0xAFF6D2,9,lip)
    edge(0xE3FFDE,8,polygon(385,243,501,243),0.92)
    edge(0xE3FFDE,8,polygon(534,243,597,243),0.86)
    spark(260,249,29);spark(768,285,21); spark(842,419,16)
    spark(372,491,19);spark(697,414,13);spark(465,743,13)
    edge(0xD3FFAB,8,shape,0.24)
    g.restoreGState()
}
func menuIcon() throws {
    var rect = CGRect(x:0,y:0,width:18,height:18)
    guard let g = CGContext(root.appendingPathComponent("Menu.pdf") as CFURL,
                            mediaBox:&rect,nil) else {throw CocoaError(.fileWriteUnknown)}
    g.beginPDFPage(nil)
    g.translateBy(x:0,y:18)
    g.scaleBy(x:1,y:-1)
    g.setFillColor(color(0));g.setLineCap(.round)
    func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ r: CGFloat) -> CGPath {
        CGPath(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerWidth:r,cornerHeight:r,transform:nil)
    }
    g.line(path {p in p.m(9.3,16);p.c(9.5,10.4,8.45,10,5.7,7.4)},color(0),1.7)
    g.line(path {p in p.m(9.3,12);p.c(9.65,9.5,9.8,8.6,13,5.9)},color(0),1.65)
    g.paint(path{p in p.m(0.5,4.4);p.c(5.6,3.8,8.9,5.1,8.5,10.6);p.c(3.8,11.1,1.1,8.85,0.5,4.4)},color(0))
    g.paint(path{p in p.m(17.4,1.2);p.c(17.9,6.1,15.5,9.3,9.9,9.1);p.c(9.2,3.9,12.0,1.5,17.4,1.2)},color(0))
    g.paint(path {p in p.m(2.6,16.6);p.c(3,13.2,14.2,13.2,15.4,16.6)},color(0))
    g.endPDFPage();g.closePDF()
}
// Package each point size at both display scales as a PNG inside the ICNS.
func chunk(_ code: String, _ body: Data) -> Data {
    var result = Data(code.utf8)
    var size = UInt32(body.count + 8).bigEndian
    withUnsafeBytes(of: &size) { result.append(contentsOf: $0) }
    result.append(body)
    return result
}

try menuIcon()
var images = Data()
for (points, normal, retina) in [(16, "icp4", "ic11"), (32, "icp5", "ic12"),
                                (128, "ic07", "ic13"), (256, "ic08", "ic14"),
                                (512, "ic09", "ic10")] {
    for code in [normal, retina] {
        let size = points * (code == retina ? 2 : 1)
        let ctx = CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:0,
                            space:rgb,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.translateBy(x:0,y:CGFloat(size))
        ctx.scaleBy(x:CGFloat(size)/1024,y:-CGFloat(size)/1024)
        draw(ctx,size:size)
        let png = NSMutableData()
        let dest = CGImageDestinationCreateWithData(png,"public.png" as CFString,1,nil)!
        CGImageDestinationAddImage(dest,ctx.makeImage()!,nil)
        precondition(CGImageDestinationFinalize(dest))
        images.append(chunk(code,png as Data))
    }
}
try chunk("icns",images).write(to:root.appendingPathComponent("Terrarium.icns"),options:.atomic)

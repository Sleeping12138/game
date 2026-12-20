// Apple system fonts; no font, texture or image downloads.
// All imagery is sampled from the user's Godot captures by compose.py.
import AppKit

struct Shot: Decodable {
    let number: String
    let name: String
    let tag: String
    let path: String
    let time: String
}
struct Page: Decodable {
    let kind: String
    let file: String
    let shots: [Shot]
    let speed: String
}

typealias F = CGFloat
let font = "AvenirNext-DemiBold", title = "Baskerville", mono = "Menlo"
let ink = color(0x071716), pine = color(0x0f2925), gold = color(0xf2cc82)
let pearl = color(0xfff3d6), moss = color(0x9fc8af), line = color(0x46665a)
func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed: F(rgb >> 16)/255, green: F((rgb >> 8) & 255)/255,
            blue: F(rgb & 255)/255, alpha: 1)
}
var height: F = 0
func rect(_ x:F, _ y:F, _ w:F, _ h:F) -> NSRect {
    NSRect(x:x,y:height-y-h,width:w,height:h)
}
func box(_ x:F,_ y:F,_ w:F,_ h:F,_ c:NSColor) {
    c.setFill()
    NSBezierPath(rect:rect(x,y,w,h)).fill()
}
func frame(_ x:F,_ y:F,_ w:F,_ h:F,_ c:NSColor) {
    c.setStroke()
    let p=NSBezierPath(rect:rect(x-1,y-1,w+2,h+2))
    p.lineWidth=2
    p.stroke()
}
func text(_ s:String,_ x:F,_ y:F,_ size:F,_ c:NSColor,_ face:String=font,
          _ spacing:F=0,_ alignment:F=0) {
    let a:[NSAttributedString.Key:Any] = [
        .font:NSFont(name:face,size:size) ?? NSFont.systemFont(ofSize:size),
        .foregroundColor:c,.kern:spacing
    ]
    let str=NSAttributedString(string:s,attributes:a)
    let bounds=str.size()
    str.draw(at:NSPoint(x:x-(bounds.width-spacing)*alignment, y:height-y-bounds.height/2))
}
func picture(_ shot:Shot,_ x:F,_ y:F,_ w:F,_ h:F) {
    guard let image=NSImage(contentsOfFile:shot.path) else { fatalError("Bad image \(shot.path)") }
    let scale = min(image.size.width/w,image.size.height/h)
    let src=NSRect(x:(image.size.width-w*scale)/2, y:(image.size.height-h*scale)/2,
                   width:w*scale,height:h*scale)
    image.draw(in:rect(x,y,w,h),from:src,operation:.copy,fraction:1)
}
// Four cut leaves around a star. Doubles as a section divider on the proof sheets.
func sprig(_ x:F, _ y:F, _ r:F) {
    let path=NSBezierPath()
    func p(_ dx:F, _ dy:F, _ i:Int) -> NSPoint {
        let a=F(i) * F.pi/2
        return NSPoint(x:x + r*(dx*cos(a)-dy*sin(a)),y:height-y+r*(dx*sin(a)+dy*cos(a)))
    }
    for i in 0..<4 {
        path.move(to:p(0,0.2,i))
        path.curve(to:p(0,1,i),controlPoint1:p(-0.24,0.53,i),controlPoint2:p(-0.11,0.67,i))
        path.curve(to:p(0,0.2,i),controlPoint1:p(0.10,0.65,i),controlPoint2:p(0.21,0.60,i))
        path.close()
    }
    gold.setFill()
    path.fill()
}
func page(_ w:Int,_ h:Int,_ file:String,_ opaque:Bool=true,_ draw:()->Void) throws {
    let image=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,
        bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,
        colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    height=F(h)
    NSGraphicsContext.saveGraphicsState()
    let ctx=NSGraphicsContext(bitmapImageRep:image)!
    NSGraphicsContext.current=ctx
    ctx.imageInterpolation = .high
    ctx.cgContext.clear(CGRect(x:0,y:0,width:w,height:h))
    if opaque {
        NSGradient(starting:pine,ending:ink)!.draw(in:rect(0,0,F(w),F(h)),angle:-72)
    }
    draw()
    ctx.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    let bytes=image.representation(using:.png,properties:[:])!
    try bytes.write(to:URL(fileURLWithPath:file))
}
func banner(_ label:String,_ width:F,_ inset:F) {
    sprig(inset+19,55,21)
    text("DUSKKEEP",inset+61,55,23,gold,font,5)
    box(inset+268,42,1,26,line)
    text("DARK FOREST",inset+298,55,19,moss,font,3)
    text(label,width-inset,55,20,gold,font,3,1)
}
func assemble(_ p:Page) throws {
    let shot=p.shots[0]
    switch p.kind {
    case "detail":
        // Keep the single-frame PNG clean, with no labels or crop.
        let rep=NSBitmapImageRep(data:try Data(contentsOf:URL(fileURLWithPath:shot.path)))!
        let data=rep.representation(using:.png,properties:[:])!
        try data.write(to:URL(fileURLWithPath:p.file))
    case "overview":
        try page(2400,4000,p.file) {
            banner("VFX  /  01 – 10",2400,64)
            text("The Dark Forest",64,146,94,pearl,title)
            text("VISUAL EFFECTS",2336,158,30,moss,font,6,1)
            box(64,224,2272,1,line)
            for (j,s) in p.shots.enumerated() {
                let x=F(64 + (j%2)*1152), y=F(256 + (j/2)*741)
                picture(s,x,y,1120,630)
                frame(x,y,1120,630,line)
                text(s.number,x+3,y+677,33,gold,mono,0)
                box(x+69,y+660,2,34,line)
                text(s.name,x+96,y+676,45,pearl,title)
                text(s.tag,x+1120,y+677,20,moss,font,2,1)
            }
            box(64,3952,1098,1,line)
            sprig(1200,3952,19)
            box(1238,3952,1098,1,line)
        }
    case "strip":
        try page(3300,598,p.file) {
            text(shot.number,44,63,29,gold,mono,1)
            box(106,44,2,38,line)
            text(shot.name,138,61,50,pearl,title)
            text("DUSKKEEP     /     "+shot.tag,3256,61,22,moss,font,3,1)
            for (j,s) in p.shots.enumerated() {
                let x=F(44+646*j)
                picture(s,x,125,628,353.25)
                frame(x,125,628,353.25,line)
                let end=x+314
                box(x,537,204,1,line)
                text(s.time,end,537,23,gold,mono,0,0.5)
                box(x+424,537,204,1,line)
            }
        }
    case "comparison":
        try page(1920,1080,p.file) {
            banner("DESIGN STUDIES   /   "+shot.number,1920,56)
            box(56,103,1808,1,line)
            text(shot.name,960,185,79,pearl,title,0,0.5)
            text(shot.tag,960,255,21,gold,font,3,0.5)
            for (i,s) in p.shots.enumerated() {
                let x=F(24+628*i)
                let middle=x+308
                // Fits 3 × 616 px panels; keep the full width of area attacks.
                picture(s,x,316,616,348)
                frame(x,316,616,348,i==1 ? gold:line)
                text(["A","B","C"][i],middle,732,29,gold,mono,0,0.5)
                box(x+160,732,108,1,line)
                box(x+348,732,108,1,line)
                text(["Restrained","Balanced","Ornate"][i],middle,803,53,pearl,title,0,0.5)
            }
            box(56,920,1808,1,line)
            sprig(76,996,17)
            text("SYNCHRONIZED VIEW",115,996,21,moss,font,3)
            text(p.speed,1864,996,24,gold,font,3,1)
        }
    case "intro":
        try page(1920,1080,p.file) {
            picture(shot,0,0,1920,1080)
            NSGradient(starting:ink,ending:ink.withAlphaComponent(0.10))!.draw(in:rect(0,0,1920,1080),angle:0)
            sprig(115,364,25)
            text("DUSKKEEP",170,364,32,gold,font,7)
            text("The Dark Forest",86,508,116,pearl,title)
            box(96,626,724,2,line)
            text("VISUAL EFFECTS     /     01 – 10",96,699,25,moss,font,4)
        }
    case "overlay":
        try page(1920,1080,p.file,false) {
            // Leave the subject, warning radius and centre of the image untouched.
            NSGradient(starting:ink.withAlphaComponent(0.94),ending:ink.withAlphaComponent(0))!
                .draw(in:rect(0,841,1920,239),angle:90)
            sprig(70,948,18)
            text("DUSKKEEP     /     "+shot.tag,109,948,19,moss,font,2.6)
            text(shot.number,50,1013,37,gold,mono)
            box(121,989,2,46,line)
            text(shot.name,148,1010,56,pearl,title)
            text(p.speed,1868,1016,22,gold,font,2,1)
        }
    default: fatalError(p.kind)
    }
}
let data=try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
for p in try JSONDecoder().decode([Page].self,from:data) {
    try autoreleasepool { try assemble(p) }
}

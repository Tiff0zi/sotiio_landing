import Cocoa
import SceneKit
import Metal
import AVFoundation
import CoreVideo
import simd

let args = CommandLine.arguments
let output = args.count > 1 ? args[1] : "walkthrough.mp4"
let previewOnly = args.contains("--preview")
let mobile = args.contains("--mobile")
let W = mobile ? 960 : 1280, H = mobile ? 540 : 720, fps = 30
let bitrate = mobile ? 650_000 : 1_200_000
let checkPrefix = mobile ? "real-mobile" : "real"
let duration = 10.0
let work = URL(fileURLWithPath:output).deletingLastPathComponent()
try FileManager.default.createDirectory(at:work, withIntermediateDirectories:true)
guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { fatalError("Metal unavailable") }

func color(_ hex:UInt32, _ alpha:CGFloat = 1) -> NSColor {
    NSColor(srgbRed:CGFloat((hex>>16)&255)/255, green:CGFloat((hex>>8)&255)/255, blue:CGFloat(hex&255)/255, alpha:alpha)
}
let ink = color(0x24365F), muted = color(0xC6CBE4), orange = color(0xFF704E)
let pastels:[NSColor] = [color(0xB9CDFB), color(0xCFC4F6), color(0xB8E5DC), color(0xFFD9C4)]
func fill(_ rect:NSRect, _ c:NSColor, _ radius:CGFloat = 0) {
    c.setFill()
    NSBezierPath(roundedRect:rect, xRadius:radius, yRadius:radius).fill()
}
func line(_ a:CGPoint, _ b:CGPoint, _ c:NSColor, _ width:CGFloat) {
    c.setStroke(); let p=NSBezierPath(); p.move(to:a); p.line(to:b); p.lineWidth=width; p.lineCapStyle = .round; p.stroke()
}
func text(_ s:String, _ p:CGPoint, _ size:CGFloat, _ weight:NSFont.Weight = .regular, _ c:NSColor? = nil) {
    (s as NSString).draw(at:p,withAttributes:[.font:NSFont.systemFont(ofSize:size,weight:weight),.foregroundColor:c ?? ink])
}
func paragraphs(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ count:Int,_ seed:Int) {
    for i in 0..<count {
        let length = width * ([1.0,0.94,1.0,0.82,0.97,0.7][(i+seed)%6])
        fill(NSRect(x:x,y:y+CGFloat(i)*35,width:length,height:12),muted,6)
    }
}
func landscape(_ r:NSRect,_ index:Int) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect:r,xRadius:22,yRadius:22).addClip()
    fill(r,pastels[index%pastels.count])
    for j in 0..<3 {
        let p=NSBezierPath(); let base=r.minY+r.height*(0.43+CGFloat(j)*0.16)
        p.move(to:NSPoint(x:r.minX,y:base))
        p.curve(to:NSPoint(x:r.maxX,y:base-16),controlPoint1:NSPoint(x:r.minX+r.width*0.35,y:base+90),controlPoint2:NSPoint(x:r.minX+r.width*0.68,y:base-90))
        p.line(to:NSPoint(x:r.maxX,y:r.maxY));p.line(to:NSPoint(x:r.minX,y:r.maxY));p.close()
        color([UInt32(0xADBEF1),0x92ACDC,0x809DCF][j],0.83).setFill();p.fill()
    }
    NSGraphicsContext.restoreGraphicsState()
}
func chart(_ r:NSRect,_ index:Int) {
    fill(r,color(0xF5F6FC),18)
    for i in 0..<4 {
        let bh=r.height*CGFloat([0.3,0.5,0.7,0.88][(i+index)%4])
        fill(NSRect(x:r.minX+24+CGFloat(i)*(r.width-48)/4,y:r.maxY-20-bh,width:(r.width-68)/5,height:bh),pastels[(i+index)%4],8)
    }
}
func table(_ r:NSRect) {
    fill(r,color(0xF8F9FD),14)
    color(0xC6CDE5).setStroke(); let box=NSBezierPath(roundedRect:r,xRadius:14,yRadius:14); box.lineWidth=3;box.stroke()
    fill(NSRect(x:r.minX+3,y:r.minY+3,width:r.width-6,height:r.height/4),color(0xDCE2F5),11)
    for i in 1...3 { line(CGPoint(x:r.minX,y:r.minY+CGFloat(i)*r.height/4),CGPoint(x:r.maxX,y:r.minY+CGFloat(i)*r.height/4),color(0xC6CDE5),3) }
    for i in 1...2 { line(CGPoint(x:r.minX+CGFloat(i)*r.width/3,y:r.minY),CGPoint(x:r.minX+CGFloat(i)*r.width/3,y:r.maxY),color(0xC6CDE5),3) }
    for row in 0..<4 {for col in 0..<3 { fill(NSRect(x:r.minX+20+CGFloat(col)*r.width/3,y:r.minY+CGFloat(row)*r.height/4+19,width:r.width/4,height:9),muted,4) }}
}
func tree(_ r:NSRect,_ idx:Int) {
    let nw=r.width*0.28, nh=r.height*0.20
    let root=CGPoint(x:r.midX,y:r.minY+nh/2)
    for i in 0..<3 {
        let x=r.minX+CGFloat(i)*(r.width-nw)/2
        let yc=r.maxY-nh/2
        line(CGPoint(x:root.x,y:root.y+nh/2),CGPoint(x:root.x,y:r.midY),color(0xA1B0D5),5)
        line(CGPoint(x:root.x,y:r.midY),CGPoint(x:x+nw/2,y:r.midY),color(0xA1B0D5),5)
        line(CGPoint(x:x+nw/2,y:r.midY),CGPoint(x:x+nw/2,y:yc-nh/2),color(0xA1B0D5),5)
        fill(NSRect(x:x,y:yc-nh/2,width:nw,height:nh),pastels[(i+idx+1)%4],13)
    }
    fill(NSRect(x:root.x-nw/2,y:root.y-nh/2,width:nw,height:nh),pastels[idx%4],13)
}
func smooth(_ value:Double)->Double {let t=max(0,min(1,value));return t*t*t*(t*(t*6-15)+10)}
func window(_ value:Double,_ start:Double,_ end:Double)->Double {smooth((value-start)/(end-start))}
func mix(_ a:SIMD3<Float>,_ b:SIMD3<Float>,_ t:Double)->SIMD3<Float> {a+(b-a)*Float(t)}

func articleTexture(_ index:Int)->NSImage {
    let image=NSImage(size:NSSize(width:1600,height:900));image.lockFocusFlipped(true)
    fill(NSRect(x:0,y:0,width:1600,height:900),.white)
    fill(NSRect(x:65,y:40,width:1470,height:65),color(0xEEF0F6),32)
    fill(NSRect(x:72,y:47,width:730,height:51),.white,26)
    fill(NSRect(x:340,y:66,width:180,height:13),color(0x556176),6)
    fill(NSRect(x:1100,y:66,width:160,height:13),color(0xA7AFBF),6)
    fill(NSRect(x:72,y:143,width:630,height:25),ink,8)
    fill(NSRect(x:64,y:210,width:1472,height:625),color(0xF5F6F9),22)
    fill(NSRect(x:67,y:213,width:1466,height:619),.white,20)
    fill(NSRect(x:105,y:245,width:150,height:16),orange,5)
    fill(NSRect(x:105,y:292,width:330,height:23),ink,7)
    if index==0 {
        table(NSRect(x:105,y:350,width:760,height:380))
        paragraphs(930,350,540,5,0)
        landscape(NSRect(x:930,y:570,width:540,height:200),2)
        paragraphs(105,770,760,1,1)
    } else {
        paragraphs(105,350,740,5,2)
        chart(NSRect(x:960,y:340,width:500,height:420),1)
        landscape(NSRect(x:105,y:575,width:310,height:195),0)
        paragraphs(470,575,390,5,3)
    }
    image.unlockFocus();return image
}

struct Cell:Decodable {let id:String;let x:Float;let z:Float;let color:UInt32;let alpha:CGFloat}
let cells=try JSONDecoder().decode([Cell].self,from:Data(contentsOf:URL(fileURLWithPath:"tools/knowledge-videos/sotiio-cells.json")))
let targetIDs=["L4-1-01-01","L4-4-03-02"]
let targetCells=targetIDs.map{id in cells.first{$0.id==id}!}
let scene=SCNScene();scene.background.contents=NSColor.white
let mapRoot=SCNNode();scene.rootNode.addChildNode(mapRoot)
func material(_ c:NSColor)->SCNMaterial {let m=SCNMaterial();m.diffuse.contents=c;m.lightingModel = .constant;return m}
func hexPath(_ radius:CGFloat)->NSBezierPath {
    let p=NSBezierPath()
    for i in 0..<6 {
        // Production Pixi geometry: 60*i - 30 degrees, radius 42, white stroke 2.
        let a=CGFloat(i)*CGFloat.pi/3-CGFloat.pi/6
        let v=CGPoint(x:cos(a)*radius,y:sin(a)*radius)
        if i==0 {p.move(to:v)} else {p.line(to:v)}
    }
    p.close();return p
}
var selectedNodes=[String:SCNNode]()
var selectedMaterials=[String:SCNMaterial]()
var selectedColors=[String:NSColor]()
for c in cells {
    let node=SCNNode();node.position=SCNVector3(c.x,0,c.z)
    // Same palette and level opacity as getFillStyle() in the production viewer.
    let tint=color(c.color).blended(withFraction:1-c.alpha,of:.white)!
    let hex=SCNShape(path:hexPath(0.411),extrusionDepth:0.001)
    let m=material(tint);hex.materials=[m]
    let face=SCNNode(geometry:hex);face.eulerAngles.x = -.pi/2;node.addChildNode(face)
    mapRoot.addChildNode(node)
    if targetIDs.contains(c.id) {selectedNodes[c.id]=node;selectedMaterials[c.id]=m;selectedColors[c.id]=tint}
}

func segment(_ from:SIMD3<Float>,_ to:SIMD3<Float>)->SCNNode {
    let delta=to-from
    let shape=SCNCylinder(radius:0.009,height:CGFloat(simd_length(delta)));shape.radialSegmentCount=8
    shape.materials=[material(color(0xFC693B))]
    let node=SCNNode(geometry:shape);node.simdPosition=(from+to)/2
    node.simdOrientation=simd_quatf(from:SIMD3<Float>(0,1,0),to:simd_normalize(delta));return node
}
var pages=[SCNNode](),reticles=[SCNNode]()
for (i,c) in targetCells.enumerated() {
    let group=SCNNode();group.position=SCNVector3(c.x,-0.5,c.z)
    let g=SCNPlane(width:0.66,height:0.37125);g.cornerRadius=0.005
    let m=SCNMaterial();m.diffuse.contents=articleTexture(i);m.lightingModel = .constant
    m.diffuse.mipFilter = .linear;m.diffuse.minificationFilter = .linear;m.diffuse.magnificationFilter = .linear
    g.materials=[m]
    let paper=SCNNode(geometry:g);paper.eulerAngles.x = -.pi/2
    group.addChildNode(paper);group.opacity=0;scene.rootNode.addChildNode(group);pages.append(group)

    let focus=SCNNode();focus.position=SCNVector3(c.x,0.025,c.z)
    for sx:Float in [-1,1] {for sz:Float in [-1,1] {
        let a=SIMD3<Float>(sx*0.47,0,sz*0.5)
        focus.addChildNode(segment(a,a+SIMD3<Float>(-sx*0.13,0,0)))
        focus.addChildNode(segment(a,a+SIMD3<Float>(0,0,-sz*0.13)))
    }}
    focus.opacity=0;mapRoot.addChildNode(focus);reticles.append(focus)
}

let camera=SCNNode();camera.camera=SCNCamera()
camera.camera!.projectionDirection = .horizontal;camera.camera!.fieldOfView=66
camera.camera!.zNear=0.002;camera.camera!.zFar=80;camera.camera!.wantsHDR=false
scene.rootNode.addChildNode(camera)
let renderer=SCNRenderer(device:device,options:nil);renderer.scene=scene;renderer.pointOfView=camera;renderer.autoenablesDefaultLighting=false
let overview=SIMD3<Float>(0,14.4,0)
func setCamera(_ raw:Double) {
    let time=raw.truncatingRemainder(dividingBy:duration)
    let cycle=duration/2
    let cyclePosition=time/cycle
    let active=Int(floor(cyclePosition)) % 2
    let phase=cyclePosition-floor(cyclePosition)
    // Continuous cosine position: the perceptual zoom speed is sinusoidal.
    // Turning points have zero instantaneous speed, with no held intervals.
    let depth=0.5-0.5*cos(2*Double.pi*phase)
    let c=targetCells[active]
    let approach=window(depth,0,0.62)
    var position=mix(overview,SIMD3<Float>(c.x,0,c.z),approach)
    position.y=Float((Double(overview.y)+0.5)*pow(0.51/(Double(overview.y)+0.5),depth)-0.5)
    SCNTransaction.begin();SCNTransaction.disableActions=true
    for i in 0..<2 {
        let currentDepth=i==active ? depth : 0
        let reveal=window(currentDepth,0.68,0.94)
        let aim=(i==active && phase<0.5) ? window(depth,0.008,0.09)*(1-window(depth,0.55,0.77)) : 0
        let target=targetCells[i]
        pages[i].opacity=CGFloat(reveal)
        selectedNodes[target.id]!.opacity=CGFloat(1-reveal)
        selectedMaterials[target.id]!.diffuse.contents=selectedColors[target.id]!.blended(withFraction:CGFloat(aim*0.9),of:color(0xFC693B))!
        reticles[i].opacity=CGFloat(aim)
        let scale=Float(1.15-0.15*window(currentDepth,0,0.2))
        reticles[i].simdScale=SIMD3<Float>(repeating:scale)
    }
    camera.simdPosition=position
    camera.look(at:SCNVector3(position.x,-1,position.z),up:SCNVector3(0,0,-1),localFront:SCNVector3(0,0,-1))
    SCNTransaction.commit();SCNTransaction.flush()
}
func saveImage(_ img:NSImage,_ name:String) {
    guard let tiff=img.tiffRepresentation,let rep=NSBitmapImageRep(data:tiff),let png=rep.representation(using:.png,properties:[:]) else {return}
    try? png.write(to:URL(fileURLWithPath:".build/knowledge-videos/sotiio").appendingPathComponent(name))
}
if args.contains("--map-only") {
    setCamera(0)
    SCNTransaction.begin();SCNTransaction.disableActions=true
    camera.camera!.usesOrthographicProjection=true
    camera.camera!.orthographicScale=22.8
    camera.simdPosition=SIMD3<Float>(0,24,0.315)
    camera.look(at:SCNVector3(0,-1,0.315),up:SCNVector3(0,0,-1),localFront:SCNVector3(0,0,-1))
    SCNTransaction.commit();SCNTransaction.flush()
    let img=renderer.snapshot(atTime:0,with:NSSize(width:1400,height:1200),antialiasingMode:.multisampling4X)
    let rep=NSBitmapImageRep(data:img.tiffRepresentation!)!
    try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:output))
    print("Static map saved: \(output)")
    exit(0)
}
print("Production geometry: \(cells.count) cells; no names; two zooms into content; \(duration)s")
fflush(stdout)
if previewOnly {
    for t in [0.0,0.5,1.0,1.5,2.0,2.5,3.0,4.5,5.0,7.5,10.0] {
        setCamera(t)
        saveImage(renderer.snapshot(atTime:t,with:NSSize(width:1280,height:720),antialiasingMode:.multisampling4X),String(format:"preview-%04d.png",Int(t*100)))
        print("Preview \(t)s")
    }
    exit(0)
}

let url=URL(fileURLWithPath:output)
if FileManager.default.fileExists(atPath:url.path) {try FileManager.default.removeItem(at:url)}
let writer=try AVAssetWriter(outputURL:url,fileType:.mp4)
writer.shouldOptimizeForNetworkUse=true
let input=AVAssetWriterInput(mediaType:.video,outputSettings:[
    AVVideoCodecKey:AVVideoCodecType.h264,
    AVVideoWidthKey:W,AVVideoHeightKey:H,
    AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:bitrate,AVVideoExpectedSourceFrameRateKey:fps,AVVideoMaxKeyFrameIntervalKey:fps*2,AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel]
])
input.expectsMediaDataInRealTime=false
let adapter=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
    kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String:W,kCVPixelBufferHeightKey as String:H,
    kCVPixelBufferMetalCompatibilityKey as String:true,
    kCVPixelBufferIOSurfacePropertiesKey as String:[:]
])
writer.add(input)
guard writer.startWriting() else {fatalError("Writer: \(String(describing:writer.error))")}
writer.startSession(atSourceTime:.zero)
var cache:CVMetalTextureCache?
guard CVMetalTextureCacheCreate(kCFAllocatorDefault,nil,device,nil,&cache)==kCVReturnSuccess else {fatalError("Texture cache")}
let samples=4
let colorDesc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm_srgb,width:W,height:H,mipmapped:false)
colorDesc.textureType = .type2DMultisample;colorDesc.sampleCount=samples;colorDesc.storageMode = .private;colorDesc.usage = .renderTarget
let multisample=device.makeTexture(descriptor:colorDesc)!
let depthDesc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:W,height:H,mipmapped:false)
depthDesc.textureType = .type2DMultisample;depthDesc.sampleCount=samples;depthDesc.storageMode = .private;depthDesc.usage = .renderTarget
let depth=device.makeTexture(descriptor:depthDesc)!
let count=Int(duration*Double(fps))
setCamera(0)
autoreleasepool {
    _ = renderer.snapshot(atTime:0,with:NSSize(width:W,height:H),antialiasingMode:.multisampling4X)
}
var firstFrameBytes:Data?
let start=Date()
for frame in 0...count {
    autoreleasepool {
        while !input.isReadyForMoreMediaData {
            if writer.status == .failed {fatalError("Writer failed: \(String(describing:writer.error))")}
            usleep(1000)
        }
        let t=Double(frame)/Double(fps);setCamera(t)
        var pixelBuffer:CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault,adapter.pixelBufferPool!,&pixelBuffer)==kCVReturnSuccess,let pb=pixelBuffer else {fatalError("Pixel buffer")}
        var cvTexture:CVMetalTexture?
        guard CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault,cache!,pb,nil,.bgra8Unorm,W,H,0,&cvTexture)==kCVReturnSuccess,let tex=CVMetalTextureGetTexture(cvTexture!) else {fatalError("Texture")}
        guard let outputTexture=tex.makeTextureView(pixelFormat:.bgra8Unorm_srgb) else {fatalError("sRGB texture view")}
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=multisample
        pass.colorAttachments[0].resolveTexture=outputTexture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.colorAttachments[0].clearColor=MTLClearColor(red:1,green:1,blue:1,alpha:1)
        pass.depthAttachment.texture=depth;pass.depthAttachment.loadAction = .clear;pass.depthAttachment.storeAction = .dontCare;pass.depthAttachment.clearDepth=1
        let command=queue.makeCommandBuffer()!
        renderer.render(atTime:t,viewport:CGRect(x:0,y:0,width:W,height:H),commandBuffer:command,passDescriptor:pass)
        command.commit();command.waitUntilCompleted()
        if command.status == .error {fatalError("GPU: \(String(describing:command.error))")}
        if frame%60==0 || frame==count {
            CVPixelBufferLockBaseAddress(pb,.readOnly)
            if frame==0 || frame==count {
                let bytes=Data(bytes:CVPixelBufferGetBaseAddress(pb)!,count:CVPixelBufferGetBytesPerRow(pb)*H)
                if frame==0 {firstFrameBytes=bytes}
                else {
                    let identical=bytes==firstFrameBytes
                    print("Loop seam: loop endpoints identical = \(identical)")
                    if !identical {
                        let a=[UInt8](firstFrameBytes!),b=[UInt8](bytes)
                        let changed=zip(a,b).reduce(0){$0+($1.0==$1.1 ? 0 : 1)}
                        print("Changed channels: \(changed) / \(bytes.count)")
                    }
                }
            }
            let context=CGContext(data:CVPixelBufferGetBaseAddress(pb),width:W,height:H,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(pb),space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue|CGBitmapInfo.byteOrder32Little.rawValue)!
            if let cg=context.makeImage() {
                let rep=NSBitmapImageRep(cgImage:cg)
                try? rep.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:".build/knowledge-videos/sotiio").appendingPathComponent(String(format:"%@-check-%03d.png",checkPrefix,frame)))
                if frame==0 {
                    let posterURL=url.deletingPathExtension().appendingPathExtension("jpg")
                    try? rep.representation(using:.jpeg,properties:[.compressionFactor:0.82])?.write(to:posterURL)
                }
            }
            CVPixelBufferUnlockBaseAddress(pb,.readOnly)
        }
        let time=CMTime(value:Int64(frame),timescale:Int32(fps))
        if frame<count {guard adapter.append(pb,withPresentationTime:time) else {fatalError("Append: \(String(describing:writer.error))")}}
        if frame%60==0 {print("Frame \(frame)/\(count), \(Int(Date().timeIntervalSince(start)))s elapsed");fflush(stdout)}
    }
}
input.markAsFinished()
let semaphore=DispatchSemaphore(value:0)
writer.finishWriting {semaphore.signal()}
semaphore.wait()
guard writer.status == .completed else {fatalError("Final writer: \(String(describing:writer.error))")}
print("Saved \(output), \(count) frames, \(duration)s, \(W)x\(H), \(fps)fps, render \(Int(Date().timeIntervalSince(start)))s")
let fileSize=(try FileManager.default.attributesOfItem(atPath:output)[.size] as! NSNumber).intValue
print("Encoded file size: \(fileSize) bytes")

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
let checkPrefix = mobile ? "web-mobile" : "web"
let duration = 8.0
let work = URL(fileURLWithPath:output).deletingLastPathComponent()
try FileManager.default.createDirectory(at:work, withIntermediateDirectories:true)
guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { fatalError("Metal unavailable") }

func color(_ hex:UInt32, _ alpha:CGFloat = 1) -> NSColor {
    NSColor(calibratedRed:CGFloat((hex>>16)&255)/255, green:CGFloat((hex>>8)&255)/255, blue:CGFloat(hex&255)/255, alpha:alpha)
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
func makeTexture(_ index:Int) -> NSImage {
    let image=NSImage(size:NSSize(width:900,height:1320))
    image.lockFocusFlipped(true)
    fill(NSRect(x:0,y:0,width:900,height:1320),.white)
    fill(NSRect(x:68,y:95,width:550-CGFloat(index%3)*45,height:37),ink,12)
    paragraphs(68,177,500,4,index)
    landscape(NSRect(x:610,y:170,width:220,height:200),index)
    fill(NSRect(x:68,y:390,width:240,height:18),pastels[index%4],8)
    paragraphs(68,448,760,5,index+1)
    if index%3 == 0 {
        tree(NSRect(x:68,y:665,width:300,height:190),index)
        paragraphs(420,665,400,6,index+2)
    } else if index%3 == 1 {
        chart(NSRect(x:535,y:670,width:290,height:220),index)
        paragraphs(68,665,405,6,index)
    } else {
        landscape(NSRect(x:68,y:665,width:320,height:215),index)
        paragraphs(440,665,380,6,index)
    }
    if index%2 == 0 {table(NSRect(x:68,y:950,width:760,height:240))}
    else {
        paragraphs(68,950,430,7,index+3)
        landscape(NSRect(x:565,y:950,width:260,height:240),index+1)
    }
    image.unlockFocus()
    return image
}
let textures=(0..<9).map { makeTexture($0) }
// Reparameterize the figure eight by distance, keeping forward speed even
// through both lobes and the shared crossing.
func figureEight(_ phase:Double)->SIMD2<Float> {
    let theta=phase*Double.pi*2
    return SIMD2<Float>(Float(4.8*sin(theta)),Float(2.8*sin(theta*2)))
}
let arcSteps=4096
let arcPoints=(0...arcSteps).map {figureEight(Double($0)/Double(arcSteps))}
var arcLengths=[Double](repeating:0,count:arcSteps+1)
for i in 1...arcSteps {
    arcLengths[i]=arcLengths[i-1]+Double(simd_length(arcPoints[i]-arcPoints[i-1]))
}
let routeLength=arcLengths[arcSteps]
func loopPoint(_ phase:Double)->SIMD2<Float> {
    let wrapped=phase-phase.rounded(.down)
    let distance=wrapped*routeLength
    var lower=0,upper=arcSteps
    while upper-lower>1 {
        let middle=(lower+upper)/2
        if arcLengths[middle]<=distance {lower=middle} else {upper=middle}
    }
    let blend=(distance-arcLengths[lower])/(arcLengths[upper]-arcLengths[lower])
    return figureEight((Double(lower)+blend)/Double(arcSteps))
}
func position(_ time:Double)->(SIMD2<Float>,SIMD2<Float>) {
    let phase=time/duration
    let p=loopPoint(phase)
    let direction=simd_normalize(loopPoint(phase+0.003)-loopPoint(phase-0.003))
    return (p,p+direction*4.5)
}
let pathSamples=(0...640).map { position(duration*Double($0)/640).0 }
struct Card {let x:Float;let z:Float;let yaw:Float;let width:Float;let height:Float}
func clearance(_ c:Card)->Float {
    var closest:Float=1000
    for p in pathSamples {
        let dx=p.x-c.x,dz=p.y-c.z
        let localX=cos(c.yaw)*dx-sin(c.yaw)*dz
        let localZ=sin(c.yaw)*dx+cos(c.yaw)*dz
        let qx=max(abs(localX)-c.width/2,0),qz=max(abs(localZ)-0.055,0)
        closest=min(closest,sqrt(qx*qx+qz*qz))
    }
    return closest
}

let scene=SCNScene()
scene.background.contents=color(0xF1F2FC)
scene.fogColor=color(0xF0F1FB)
scene.fogStartDistance=20
scene.fogEndDistance=46
scene.fogDensityExponent=1.5

let floorMat=SCNMaterial();floorMat.diffuse.contents=color(0xEBEDF9);floorMat.roughness.contents=0.95
floorMat.lightingModel = .lambert
let floor=SCNFloor();floor.reflectivity=0;floor.materials=[floorMat]
scene.rootNode.addChildNode(SCNNode(geometry:floor))

var cards=[Card]()
func addCard(_ x:Float,_ z:Float,_ yaw:Float = 0,_ width:Float = 2.7,_ height:Float = 3.96,_ tex:Int=0) {
    let c=Card(x:x,z:z,yaw:yaw,width:width,height:height)
    if clearance(c)<0.62 {return}
    if cards.contains(where:{hypot($0.x-x,$0.z-z)<1.9}) {return}
    cards.append(c)
    let body=SCNBox(width:CGFloat(width),height:CGFloat(height),length:0.065,chamferRadius:0.032)
    let bm=SCNMaterial();bm.diffuse.contents=NSColor.white;bm.lightingModel = .lambert;bm.roughness.contents=0.85
    body.materials=[bm]
    let node=SCNNode(geometry:body);node.position=SCNVector3(x,height/2+0.025,z);node.eulerAngles.y=CGFloat(yaw)
    let texture=textures[tex%textures.count]
    for side in [Float(1),Float(-1)] {
        let plane=SCNPlane(width:CGFloat(width-0.014),height:CGFloat(height-0.014));plane.cornerRadius=0.07
        let m=SCNMaterial();m.diffuse.contents=texture;m.lightingModel = .constant
        m.diffuse.mipFilter = .linear;m.diffuse.minificationFilter = .linear;m.diffuse.magnificationFilter = .linear
        plane.materials=[m]
        let face=SCNNode(geometry:plane);face.position.z=CGFloat(side)*0.034;face.eulerAngles.y=side<0 ? .pi : 0;node.addChildNode(face)
    }
    scene.rootNode.addChildNode(node)
}
addCard(-3.15,0,.pi/2,2.6,4.1,0)
addCard(3.15,0,.pi/2,2.6,4.0,5)
for (i,z) in [Float(-3.1),0,3.1].enumerated() {
    addCard(-6.5,z,.pi/2,2.8,4.0,i+1)
    addCard(6.5,z,-.pi/2,2.8,4.1,i+4)
}
for (i,x) in [Float(-3.1),0,3.1].enumerated() {
    addCard(x,-4.5,0,2.8,4.05,i+2)
    addCard(x,4.5,.pi,2.8,4.15,i+5)
}
for zi in 0..<13 {
    for xi in 0..<13 {
        let x=Float(xi-6)*3.1,z=Float(zi-6)*3.1
        let yaw:Float = ((xi+zi)%5 == 0) ? .pi/2 : Float((xi*7+zi)%5-2)*0.04
        addCard(x,z,yaw,2.6,3.7+Float((xi+zi)%4)*0.14,(xi*3+zi)%9)
    }
}

let ambient=SCNNode();ambient.light=SCNLight();ambient.light!.type = .ambient;ambient.light!.color=color(0xDEE5FF);ambient.light!.intensity=550;scene.rootNode.addChildNode(ambient)
let sun=SCNNode();sun.light=SCNLight();sun.light!.type = .directional;sun.light!.color=NSColor.white;sun.light!.intensity=400
sun.eulerAngles=SCNVector3(-0.75,-0.45,0)
sun.light!.castsShadow=true;sun.light!.shadowColor=color(0x60749B,0.16);sun.light!.shadowRadius=4;sun.light!.shadowMapSize=CGSize(width:2048,height:2048)
sun.light!.orthographicScale=25;sun.light!.maximumShadowDistance=50;sun.light!.shadowBias=0.02
scene.rootNode.addChildNode(sun)
let camera=SCNNode();camera.camera=SCNCamera();camera.camera!.projectionDirection = .horizontal;camera.camera!.fieldOfView=76
camera.camera!.zNear=0.08;camera.camera!.zFar=80;camera.camera!.wantsHDR=false
scene.rootNode.addChildNode(camera)
let renderer=SCNRenderer(device:device,options:nil);renderer.scene=scene;renderer.pointOfView=camera;renderer.autoenablesDefaultLighting=false

func setCamera(_ time:Double) {
    SCNTransaction.begin()
    SCNTransaction.disableActions = true
    let (p,a)=position(time)
    let phase=time/duration-(time/duration).rounded(.down)
    let bob=Float(sin(phase*Double.pi*24))*0.009
    camera.position=SCNVector3(p.x,1.78+bob,p.y)
    camera.look(at:SCNVector3(a.x,1.94,a.y),up:SCNVector3(0,1,0),localFront:SCNVector3(0,0,-1))
    SCNTransaction.commit()
    SCNTransaction.flush()
}
func saveImage(_ img:NSImage,_ name:String) {
    guard let tiff=img.tiffRepresentation,let rep=NSBitmapImageRep(data:tiff),let png=rep.representation(using:.png,properties:[:]) else {return}
    try? png.write(to:work.appendingPathComponent(name))
}
let minClearance=cards.map(clearance).min() ?? 0
print("Scene: \(cards.count) cards; minimum camera clearance \(String(format:"%.2f",minClearance)) m; GPU \(device.name)")
print("Figure-eight route: \(String(format:"%.2f",routeLength)) m; crossing revisited at \(duration/2)s")
fflush(stdout)
if previewOnly {
    for t in [0.0,2.0,4.0,6.0,8.0] {
        setCamera(t)
        saveImage(renderer.snapshot(atTime:t,with:NSSize(width:1280,height:720),antialiasingMode:.multisampling4X),String(format:"preview-%04d.png",Int(t*10)))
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
for frame in 0..<count {
    autoreleasepool {
        while !input.isReadyForMoreMediaData {
            if writer.status == .failed {fatalError("Writer failed: \(String(describing:writer.error))")}
            usleep(1000)
        }
        let t=duration*Double(frame)/Double(count-1);setCamera(t)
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
        pass.colorAttachments[0].clearColor=MTLClearColor(red:0.95,green:0.96,blue:0.99,alpha:1)
        pass.depthAttachment.texture=depth;pass.depthAttachment.loadAction = .clear;pass.depthAttachment.storeAction = .dontCare;pass.depthAttachment.clearDepth=1
        let command=queue.makeCommandBuffer()!
        renderer.render(atTime:t,viewport:CGRect(x:0,y:0,width:W,height:H),commandBuffer:command,passDescriptor:pass)
        command.commit();command.waitUntilCompleted()
        if command.status == .error {fatalError("GPU: \(String(describing:command.error))")}
        if frame%60==0 || frame==count-1 {
            CVPixelBufferLockBaseAddress(pb,.readOnly)
            if frame==0 || frame==count-1 {
                let bytes=Data(bytes:CVPixelBufferGetBaseAddress(pb)!,count:CVPixelBufferGetBytesPerRow(pb)*H)
                if frame==0 {firstFrameBytes=bytes}
                else {
                    let identical=bytes==firstFrameBytes
                    print("Loop seam: first and last rendered frames identical = \(identical)")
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
                try? rep.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:".build/knowledge-videos/ordinary").appendingPathComponent(String(format:"%@-check-%03d.png",checkPrefix,frame)))
                if frame==0 {
                    let posterURL=url.deletingPathExtension().appendingPathExtension("jpg")
                    try? rep.representation(using:.jpeg,properties:[.compressionFactor:0.82])?.write(to:posterURL)
                }
            }
            CVPixelBufferUnlockBaseAddress(pb,.readOnly)
        }
        let time=CMTime(value:Int64(frame),timescale:Int32(fps))
        guard adapter.append(pb,withPresentationTime:time) else {fatalError("Append: \(String(describing:writer.error))")}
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

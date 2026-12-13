import Cocoa
import AVFoundation
import CoreVideo

let args=CommandLine.arguments
let output=args.count>1 ? args[1] : "mindmap.mp4"
let mobile=args.contains("--mobile")
let W=mobile ? 960 : 1280, H=mobile ? 540 : 720, fps=30
let duration=14.0, bitrate=mobile ? 650_000 : 1_200_000
let outputURL=URL(fileURLWithPath:output)
let diagnostics=URL(fileURLWithPath:".build/knowledge-videos/mindmap")
try FileManager.default.createDirectory(at:outputURL.deletingLastPathComponent(),withIntermediateDirectories:true)
try FileManager.default.createDirectory(at:diagnostics,withIntermediateDirectories:true)
struct Cell:Decodable {let id:String;let level:Int;let sector:Int;let color:UInt32}
struct Node {let id:String;let parent:String?;var x:Double;var y:Double;let width:Double;let height:Double;let level:Int;let sector:Int;let color:UInt32}
let cells=try JSONDecoder().decode([Cell].self,from:Data(contentsOf:URL(fileURLWithPath:"tools/knowledge-videos/sotiio-cells.json")))
var nodes=[Node(id:"L1",parent:nil,x:0,y:0,width:3.3,height:1.04,level:1,sector:0,color:0x24365F)]
for (sectors,side) in [([1,5,6],-1.0),([2,3,4],1.0)] {
    var branch=[Node](),cursor=0.0
    for sector in sectors {
        let groups=cells.filter{$0.level==3 && $0.sector==sector}.sorted{$0.id<$1.id}
        let first=cursor
        let category=cells.first{$0.id=="L2-\(sector)"}!
        for group in groups {
            let prefix="L4-"+String(group.id.dropFirst(3))+"-"
            let leaves=cells.filter{$0.id.hasPrefix(prefix)}.sorted{$0.id<$1.id}
            let firstLeaf=cursor
            for leaf in leaves {
                branch.append(Node(id:leaf.id,parent:group.id,x:side*16.5,y:cursor,width:2.55,height:0.54,level:4,sector:sector,color:leaf.color))
                cursor+=0.82
            }
            branch.append(Node(id:group.id,parent:category.id,x:side*10.2,y:(firstLeaf+cursor-0.82)/2,width:3.15,height:0.72,level:3,sector:sector,color:group.color))
            cursor+=1.2
        }
        branch.append(Node(id:category.id,parent:"L1",x:side*5.2,y:(first+cursor-2.02)/2,width:3.35,height:0.88,level:2,sector:sector,color:category.color))
        cursor+=3
    }
    let center=(cursor-3)/2
    for var node in branch {node.y-=center;nodes.append(node)}
}
precondition(nodes.count==cells.count)
let nodeByID=Dictionary(uniqueKeysWithValues:nodes.map{($0.id,$0)})
let chosen=nodeByID["L4-2-04-08"]!
func nearestLeaf(_ side:Double,_ y:Double)->Node {
    nodes.filter{$0.level==4 && $0.x*side>0}.min{abs($0.y-y)<abs($1.y-y)}!
}
let targets=[chosen,nearestLeaf(-1,-chosen.y),nearestLeaf(-1,chosen.y),nearestLeaf(1,-chosen.y)]
let attacks:[(start:Double,node:Node)]=[(1.28,targets[0]),(4.7,targets[1]),(7.72,targets[2]),(11.22,targets[3])]
let attackDuration=1.5

func cg(_ hex:UInt32,_ alpha:Double=1)->CGColor {
    CGColor(srgbRed:CGFloat((hex>>16)&255)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:alpha)
}
func pale(_ hex:UInt32,_ strength:Double)->CGColor {
    CGColor(srgbRed:(CGFloat((hex>>16)&255)/255-1)*strength+1,green:(CGFloat((hex>>8)&255)/255-1)*strength+1,blue:(CGFloat(hex&255)/255-1)*strength+1,alpha:1)
}
func smooth(_ value:Double)->Double {let t=max(0,min(1,value));return t*t*t*(t*(t*6-15)+10)}
func ramp(_ value:Double,_ from:Double,_ to:Double)->Double {smooth((value-from)/(to-from))}
func rounded(_ ctx:CGContext,_ rect:CGRect,_ radius:Double,_ fill:CGColor,_ stroke:CGColor?=nil,_ thickness:Double=0.02) {
    let path=CGPath(roundedRect:rect,cornerWidth:radius,cornerHeight:radius,transform:nil)
    ctx.addPath(path);ctx.setFillColor(fill)
    if let stroke=stroke {ctx.setStrokeColor(stroke);ctx.setLineWidth(thickness);ctx.drawPath(using:.fillStroke)}else{ctx.fillPath()}
}
// Closed route, in the requested order. Each turn has sinusoidal speed,
// with no hold interval. Off-screen nodes are retained in the scene.
let route:[(time:Double,x:Double,y:Double)]=[
    (0,0,0),(1.28,12,targets[0].y),(3.2,-12,targets[1].y),
    (4.72,-12,targets[2].y),(6.72,12,targets[3].y),(8,0,0)
]
func cameraPoint(_ t:Double)->(x:Double,y:Double) {
    for i in 0..<(route.count-1) where t<=route[i+1].time {
        let a=route[i],b=route[i+1]
        let u=max(0,min(1,(t-a.time)/(b.time-a.time)))
        let mix=0.5-0.5*cos(Double.pi*u)
        return (a.x+(b.x-a.x)*mix,a.y+(b.y-a.y)*mix)
    }
    return (0,0)
}
func paint(_ ctx:CGContext,_ raw:Double) {
    let t=raw.truncatingRemainder(dividingBy:duration)
    let elapsedAttacks=attacks.reduce(0.0){$0+max(0,min(attackDuration,t-$1.start))}
    let travelTime=t-elapsedAttacks
    let current=attacks.first{t >= $0.start-0.52 && t < $0.start+attackDuration}
    let target=current?.node ?? chosen
    let local=t-(current?.start ?? -100)
    let point=cameraPoint(travelTime)
    let distance=(point.x*point.x/144+point.y*point.y/(chosen.y*chosen.y))/2
    let baseWidth=34-6*min(1,distance)
    var cameraX=point.x,cameraY=point.y,viewWidth=baseWidth
    let age=local-0.72
    // Four different nodes: accelerate inward, hit the flat surface, recoil.
    if current != nil && local>=0.16 && local<0.72 {
        let approach=(local-0.16)/0.56
        let depth=approach*approach
        let aim=ramp(depth,0,0.35)
        cameraX=point.x+(target.x-point.x)*aim;cameraY=point.y+(target.y-point.y)*aim
        viewWidth=baseWidth*pow(0.85/baseWidth,depth)
    } else if current != nil && local>=0.72 {
        let recoil=4.2-3.35*exp(-12*age)*cos(18*age)
        let retreat=ramp(local,1.04,1.5)
        viewWidth=exp(log(recoil)+(log(baseWidth)-log(recoil))*retreat)
        let move=ramp(retreat,0.35,1)
        cameraX=target.x+(point.x-target.x)*move;cameraY=target.y+(point.y-target.y)*move
    }
    let scale=Double(W)/viewWidth
    let selection=current != nil ? ramp(local,0.025,0.07)*(1-ramp(local,1.25,1.5)) : 0
    let shake=(current != nil && age>=0 && age<0.7) ? exp(-8*age) : 0
    let shiftX=sin(75*max(0,age))*18*shake*Double(W)/1280
    let shiftY=cos(62*max(0,age))*10*shake*Double(W)/1280
    let roll=sin(45*max(0,age))*0.025*shake
    ctx.setFillColor(cg(0xFFFFFF));ctx.fill(CGRect(x:0,y:0,width:W,height:H))
    ctx.setAllowsAntialiasing(true);ctx.setShouldAntialias(true)
    ctx.saveGState();ctx.translateBy(x:Double(W)/2+shiftX,y:Double(H)/2+shiftY);ctx.rotate(by:roll);ctx.scaleBy(x:scale,y:-scale);ctx.translateBy(x:-cameraX,y:-cameraY)
    // All original nodes remain present. Their hierarchy is laid out as a conventional two-sided mind map.
    for node in nodes {
        guard let parentID=node.parent,let parent=nodeByID[parentID] else{continue}
        let side=node.x<0 ? -1.0 : 1.0
        let x0=parent.x+side*parent.width/2,x1=node.x-side*node.width/2
        let reach=(x1-x0)*0.6
        ctx.beginPath();ctx.move(to:CGPoint(x:x0,y:parent.y))
        ctx.addCurve(to:CGPoint(x:x1,y:node.y),control1:CGPoint(x:x0+reach,y:parent.y),control2:CGPoint(x:x1-reach,y:node.y))
        ctx.setStrokeColor(pale(node.color,node.level==2 ? 0.8 : 0.54));ctx.setLineWidth(node.level==2 ? 0.055 : 0.032);ctx.setLineCap(.round);ctx.strokePath()
    }
    for node in nodes {
        let rect=CGRect(x:node.x-node.width/2,y:node.y-node.height/2,width:node.width,height:node.height)
        if abs(node.y-cameraY) > Double(H)/scale/2+1 || abs(node.x-cameraX)>viewWidth/2+3 {continue}
        let selected=node.id==target.id ? selection : 0
        ctx.saveGState()
        ctx.setShadow(offset:CGSize(width:0,height:0.035),blur:0.08,color:cg(0x24365F,0.07))
        let strength=node.level==1 ? 1.0 : node.level==2 ? 0.42 : node.level==3 ? 0.19 : 0.09
        rounded(ctx,rect,node.level==4 ? 0.11 : 0.17,pale(node.color,strength),pale(node.color,node.level==1 ? 1 : 0.22),0.025)
        ctx.restoreGState()
        let inset=node.level==4 ? 0.26 : 0.38
        let code=node.id.utf8.reduce(0){$0+Int($1)}
        let fraction=[0.78,0.94,0.66,0.87,1.0][code%5]
        let length=(node.width-2*inset)*fraction
        rounded(ctx,CGRect(x:node.x-length/2,y:node.y-0.047,width:length,height:0.094),0.047,node.level==1 ? cg(0xFFFFFF,0.9) : pale(node.color,0.75))
        if selected>0 {
            ctx.saveGState();ctx.setAlpha(selected)
            rounded(ctx,rect.insetBy(dx:-0.065,dy:-0.065),0.18,cg(age>=0 ? 0xEE4C5D : 0xFC693B,0.10),cg(age>=0 ? 0xEE4C5D : 0xFC693B),0.075)
            ctx.restoreGState()
        }
    }
    ctx.restoreGState()
    if current != nil && age>=0 && age<0.6 {
        let red=exp(-age/0.11)
        ctx.saveGState();ctx.translateBy(x:0,y:Double(H));ctx.scaleBy(x:1,y:-1)
        ctx.setFillColor(cg(0xF13E50,0.15*red));ctx.fill(CGRect(x:0,y:0,width:W,height:H))
        let colors=[cg(0xF13E50,0),cg(0xF13E50,0.58*red)] as CFArray
        let gradient=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:colors,locations:[0,1])!
        let center=CGPoint(x:Double(W)/2,y:Double(H)/2)
        ctx.drawRadialGradient(gradient,startCenter:center,startRadius:Double(H)*0.18,endCenter:center,endRadius:Double(W)*0.58,options:.drawsAfterEndLocation)
        ctx.restoreGState()
    }

}
if FileManager.default.fileExists(atPath:output){try FileManager.default.removeItem(at:outputURL)}
let writer=try AVAssetWriter(outputURL:outputURL,fileType:.mp4);writer.shouldOptimizeForNetworkUse=true
let input=AVAssetWriterInput(mediaType:.video,outputSettings:[AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:W,AVVideoHeightKey:H,AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:bitrate,AVVideoExpectedSourceFrameRateKey:fps,AVVideoMaxKeyFrameIntervalKey:fps*2,AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel]])
let adapter=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,kCVPixelBufferWidthKey as String:W,kCVPixelBufferHeightKey as String:H,kCVPixelBufferCGImageCompatibilityKey as String:true,kCVPixelBufferCGBitmapContextCompatibilityKey as String:true])
writer.add(input);guard writer.startWriting() else{fatalError("Writer: \(String(describing:writer.error))")};writer.startSession(atSourceTime:.zero)
for waypoint in route {
    let actual=cameraPoint(waypoint.time)
    precondition(abs(actual.x-waypoint.x)<0.000001 && abs(actual.y-waypoint.y)<0.000001)
}
let frameCount=Int(duration*Double(fps))
var first:Data?
print("Mindmap: \(nodes.count) original nodes, height 121 units, initial view height \(34*Double(H)/Double(W)); no Sotiio changes.");fflush(stdout)
for frame in 0...frameCount {
 autoreleasepool {
    while !input.isReadyForMoreMediaData {if writer.status == .failed {fatalError("Writer failed")};usleep(1000)}
    var pixel:CVPixelBuffer?;CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault,adapter.pixelBufferPool!,&pixel)
    let pb=pixel!;CVPixelBufferLockBaseAddress(pb,[])
    let ctx=CGContext(data:CVPixelBufferGetBaseAddress(pb),width:W,height:H,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(pb),space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue|CGBitmapInfo.byteOrder32Little.rawValue)!
    paint(ctx,Double(frame)/Double(fps))
    if frame==0 || frame==frameCount {
        let bytes=Data(bytes:CVPixelBufferGetBaseAddress(pb)!,count:CVPixelBufferGetBytesPerRow(pb)*H)
        if frame==0 {first=bytes}else{print("Loop endpoints identical = \(bytes==first)");precondition(bytes==first)}
    }
    if frame%30==0 || [39,42,45,48,51,54,57,59,60,61,63,66,69,72,75,141,144,153,159,161,163,165,168,173,231,237,243,249,252,336,342,348,354,357,360,363].contains(frame) {
        let rep=NSBitmapImageRep(cgImage:ctx.makeImage()!)
        try! rep.representation(using:.png,properties:[:])!.write(to:diagnostics.appendingPathComponent(String(format:mobile ? "mobile-%03d.png" : "web-%03d.png",frame)))
        if frame==0 {try! rep.representation(using:.jpeg,properties:[.compressionFactor:0.82])!.write(to:outputURL.deletingPathExtension().appendingPathExtension("jpg"))}
    }
    CVPixelBufferUnlockBaseAddress(pb,[])
    if frame<frameCount {guard adapter.append(pb,withPresentationTime:CMTime(value:Int64(frame),timescale:Int32(fps))) else{fatalError("Append failed")}}
    if frame%60==0 {print("Frame \(frame)/\(frameCount)");fflush(stdout)}
 }
}
input.markAsFinished();let done=DispatchSemaphore(value:0);writer.finishWriting{done.signal()};done.wait()
guard writer.status == .completed else{fatalError("Encoding failed: \(String(describing:writer.error))")}
print("Saved \(output), \(W)x\(H), \(duration)s; \((try! FileManager.default.attributesOfItem(atPath:output)[.size])!) bytes")

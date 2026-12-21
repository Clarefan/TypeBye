// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import CoreGraphics

enum Deck {
    static func rgb(_ hex: Int) -> Color {
        Color(.sRGB,red:Double(hex >> 16)/255,green:Double((hex >> 8) & 255)/255,blue:Double(hex & 255)/255)
    }
    static let paper = rgb(0xf6eada), ink = rgb(0x171c16), face = rgb(0x111610)
    static let type = rgb(0xfff5df), red = rgb(0xbe3a12), lit = rgb(0xff6730)
    static let metal = AngularGradient(colors:[0xf2eadc,0xb3a994,0xfffcf3,0xe1d3bc,0xfffdf4,
                                              0xbfad94,0xe9dcca,0xfff8ec,0xf2eadc].map(rgb),center:.center)

    // A single cached sheet of fine grain, independent of the moving layers.
    static let grain: CGImage? = {
        let n = 256
        var seed:UInt32 = 17
        let pixels = (0..<(n*n)).map { _ -> UInt8 in
            seed = seed &* 1664525 &+ 1013904223
            return UInt8(seed >> 24)
        }
        guard let provider = CGDataProvider(data:Data(pixels) as CFData) else {return nil}
        return CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:n,
                       space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGBitmapInfo(rawValue:0),
                       provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent)
    }()
}

struct DeckCasing: ViewModifier {
    func body(content:Content) -> some View {
        let inner = RoundedRectangle(cornerRadius:11,style:.continuous)
        let edge = RoundedRectangle(cornerRadius:20,style:.continuous)
        content
            .background(Deck.paper)
            .clipShape(RoundedRectangle(cornerRadius:6,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:6,style:.continuous).strokeBorder(Deck.ink,lineWidth:1))
            .padding(5)
            .background(Deck.paper,in:inner)
            .overlay(inner.strokeBorder(Deck.ink,lineWidth:2.5))
            .padding(8)
            .background(LinearGradient(colors:[Deck.rgb(0xfff9ed),Deck.paper,Deck.rgb(0xcbbda7)],
                                       startPoint:.topLeading,endPoint:.bottomTrailing),in:edge)
            .overlay(edge.strokeBorder(.white.opacity(0.45),lineWidth:1))
            .overlay {
                if let grain=Deck.grain {
                    Image(decorative:grain,scale:2).resizable(resizingMode:.tile)
                        .interpolation(.none).opacity(0.075).blendMode(.multiply)
                        .clipShape(edge).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .overlay {
                VStack {
                    screws
                    Spacer()
                    screws
                }.padding(17).allowsHitTesting(false).accessibilityHidden(true)
            }
            .background(edge.fill(Deck.rgb(0x988770)).offset(y:4))
            .padding(.bottom,4)
    }
    private var screws: some View {
        HStack {
            screw
            Spacer()
            screw.rotationEffect(.degrees(74))
        }
    }
    private var screw: some View {
        Circle().fill(Deck.metal)
            .overlay(Circle().fill(Deck.rgb(0x57452c).opacity(0.65)))
            .overlay(Capsule().fill(Deck.ink).frame(width:5,height:1).rotationEffect(.degrees(-53)))
            .frame(width:6,height:6).shadow(color:.black.opacity(0.25),radius:0.4,y:-0.5)
    }
}

private struct TapePack: View, Equatable {
    let takeUp: Bool
    var body: some View {
        let black = [0x11150f,0x030b08,0x1a1a10,0x0b0e09,0x343126,0x080b08,0x28291d,0x11150f]
        let clear = [0x9d8d75,0xfaf1e2,0xfff8ee,0xc9b69d,0xf2e9db,0xfff8e8,0xb6a892,0xefe4d1,0x9d8d75]
        Circle()
            .fill(AngularGradient(colors:(takeUp ? clear:black).map(Deck.rgb),center:.center))
            .overlay {
                Canvas { context, size in
                    let s=size.width
                    let n=takeUp ? 7 : 24
                    for i in 0..<n {
                        let r=s * (0.305 + 0.19 * CGFloat(i)/CGFloat(n))
                        let rect=CGRect(x:s/2-r+cos(Double(i))*0.6,y:s/2-r+sin(Double(i))*0.7,width:r*2,height:r*2)
                        let path=Path(ellipseIn:rect)
                        let opacity=takeUp ? 0.48 : [0.09,0.19,0.26,0.12,0.05][i%5]
                        context.stroke(path,with:.color(Deck.rgb(0xffebc9).opacity(opacity)),lineWidth:takeUp ? 1.3:0.65)
                    }
                }
            }
            .overlay(Circle().strokeBorder(.black.opacity(takeUp ? 0.08:0.55),lineWidth:1))
            .frame(width:161,height:161)
    }
}

private struct Rotor: View, Equatable {
    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(colors:[0x8b260d,0xd94c1e,0xda5526,0x9a2e10,0xe66530,0x932d0c].map(Deck.rgb),center:.center))
                .overlay(Circle().strokeBorder(Deck.red.opacity(0.5),lineWidth:1))
            ForEach(0..<3,id:\.self) { n in
                Path { path in
                    let center=CGPoint(x:51,y:51)
                    path.addArc(center:center,radius:43,startAngle:.degrees(12),endAngle:.degrees(103),clockwise:false)
                    path.addArc(center:center,radius:26,startAngle:.degrees(103),endAngle:.degrees(12),clockwise:true)
                    path.closeSubpath()
                }.fill(LinearGradient(colors:[Deck.rgb(0x46190b),Deck.rgb(0x962b0d)],startPoint:.trailing,endPoint:.leading))
                    .opacity([0.86,0.66,0.8][n])
                    .rotationEffect(.degrees(Double(n)*120))
            }
            Circle().fill(Deck.rgb(0x0b100b)).frame(width:54,height:54)
                .shadow(color:Deck.rgb(0x421b0a),radius:0.35,x:-2,y:1)
            Circle().stroke(Deck.rgb(0x68563a),lineWidth:1.4).frame(width:7,height:7).offset(x:11)
        }.frame(width:102,height:102)
    }
}

private struct TapeReel: View {
    let takeUp: Bool
    let angle: Double
    var body: some View {
        ZStack {
            Circle().fill(Deck.rgb(takeUp ? 0xa19681:0x877e66)).offset(x:-3.5,y:4)
                .shadow(color:.black.opacity(0.22),radius:3,y:2)
            Circle().fill(AngularGradient(colors:[0xfffaf3,0xcebda3,0xdfd2bb,0xfffcf4,0xb4a690,0xfffaf3].map(Deck.rgb),center:.center))
            Circle().fill(Deck.paper.shadow(.inner(color:.black.opacity(0.4),radius:2,x:2,y:3)))
                .frame(width:172,height:172)
            TapePack(takeUp:takeUp).equatable().rotationEffect(.degrees(angle))
            Circle().fill(Deck.rgb(0x3a2214)).frame(width:107,height:107)
                .offset(x:-4,y:1).shadow(color:.black.opacity(0.64),radius:1,x:-3,y:1)
            Rotor().equatable().rotationEffect(.degrees(angle))
        }.frame(width:190,height:190)
    }
}

// The ferrule and glass stay fixed. Only the light inside the lens changes.
struct RecordingLamp: View {
    let lit: Bool

    private var lens: some View {
        ZStack {
            Circle().fill(RadialGradient(stops:lit ? [
                .init(color:Deck.rgb(0xfff5b0),location:0),
                .init(color:Deck.rgb(0xffcb5c),location:0.22),
                .init(color:Deck.rgb(0xff7824),location:0.51),
                .init(color:Deck.rgb(0xee3c09),location:0.75),
                .init(color:Deck.rgb(0x982006),location:1)
            ] : [
                .init(color:Deck.rgb(0x71432c),location:0),
                .init(color:Deck.rgb(0x4b271d),location:0.52),
                .init(color:Deck.rgb(0x1b100d),location:1)
            ],center:UnitPoint(x:0.49,y:0.56),startRadius:0,endRadius:6.4))
            Circle().strokeBorder(LinearGradient(colors:[.black.opacity(0.52),.clear,
                Deck.rgb(0xffc680).opacity(lit ? 0.92:0.42)],startPoint:.top,endPoint:.bottom),lineWidth:0.75)
            // Window reflection curves with the dome, above the luminous core.
            Ellipse().fill(LinearGradient(colors:[.white.opacity(lit ? 0.96:0.65),.white.opacity(0.04)],
                                           startPoint:.top,endPoint:.bottom))
                .frame(width:6.1,height:2.65).rotationEffect(.degrees(-24)).offset(x:-1.35,y:-3.2)
            Circle().fill(.white.opacity(lit ? 0.98:0.82)).frame(width:1.35).offset(x:-3.55,y:-2.42)
            Circle().trim(from:0.06,to:0.215)
                .stroke(Deck.rgb(0xffefc2).opacity(lit ? 0.88:0.38),
                        style:StrokeStyle(lineWidth:0.62,lineCap:.round))
                .padding(1.1)
        }.frame(width:12.3,height:12.3)
    }

    var body: some View {
        ZStack {
            // Recessed socket, satin nickel bevel and a narrow inner gasket.
            Circle().fill(LinearGradient(colors:[Deck.rgb(0x594a37),Deck.rgb(0xeee2cd)],
                                           startPoint:.topLeading,endPoint:.bottomTrailing))
                .shadow(color:.black.opacity(0.30),radius:1.0,x:0.25,y:0.9)
            Circle().fill(Deck.metal)
                .overlay(Circle().strokeBorder(LinearGradient(colors:[.white.opacity(0.98),.black.opacity(0.45)],
                                                               startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:0.6))
                .padding(0.55)
            Circle().fill(LinearGradient(colors:[Deck.rgb(0x211c17),Deck.rgb(0x514131),Deck.rgb(0xa39278)],
                                           startPoint:.top,endPoint:.bottom)).padding(1.65)
            Circle().fill(Deck.rgb(0x28140d)).padding(2.35)
            lens.shadow(color:Deck.rgb(0xff4a0b).opacity(lit ? 0.76:0),radius:2.6)
        }
        .frame(width:18,height:18)
        .background {
            Circle().fill(RadialGradient(colors:[Deck.rgb(0xff6a19).opacity(0.44),Deck.rgb(0xff7823).opacity(0.15),.clear],
                                         center:.center,startRadius:3,endRadius:18))
                .frame(width:36,height:36).opacity(lit ? 1:0)
        }
        .accessibilityHidden(true)
    }
}

struct TapeReels: View {
    @Environment(\.interfaceLanguage) private var ui
    let transport: TapeTransport
    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/30,paused:!transport.running)) { _ in
            TapeFrame(transport:transport, instant:ProcessInfo.processInfo.systemUptime)
        }.accessibilityElement(children:.ignore)
            .accessibilityLabel(ui("双盘"))
            .accessibilityValue(ui(transport.running ? "转动中":"已停止"))
    }
}

struct TapeFrame: View {
    let transport: TapeTransport
    let instant: TimeInterval
    var body: some View {
        HStack(spacing:24) {
            TapeReel(takeUp:false,angle:transport.degrees(at:instant,takeUp:false))
            TapeReel(takeUp:true,angle:transport.degrees(at:instant,takeUp:true))
        }.frame(maxWidth:.infinity).padding(.top,5).padding(.bottom,4)
            .transaction { $0.animation=nil }
    }
}

struct TapeMeter: View {
    @Environment(\.interfaceLanguage) private var ui
    let level: Double
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:3).fill(RadialGradient(colors:[Deck.rgb(0xfff2d5),Deck.rgb(0xeddfbe),Deck.rgb(0xcbb892)],center:UnitPoint(x:0.5,y:0.87),startRadius:0,endRadius:97))
            Canvas { c,size in
                let x=size.width/2, y=size.height*0.96
                let marks=["−20","−10","−5","0","+3"]
                for i in 0...40 {
                    let theta = (Double(i)/20 - 1)*48*Double.pi/180
                    func p(_ radius:CGFloat) -> CGPoint {
                        CGPoint(x:x+sin(theta)*radius,y:y-cos(theta)*radius)
                    }
                    let color = i >= 33 ? Deck.red : Deck.ink
                    var path=Path()
                    path.move(to:p(60));path.addLine(to:p(i%5==0 ? 49:55))
                    c.stroke(path,with:.color(color),lineWidth:i%5==0 ? 1.45:0.75)
                    if i%10==0 {
                        let t=Text(verbatim:marks[i/10]).font(.system(size:9,weight:.semibold)).foregroundColor(color)
                        c.draw(t,at:p(69))
                    }
                }
            }
            Text("VU").font(.system(size:12,weight:.bold,design:.serif)).foregroundStyle(Deck.ink).offset(y:18)
            Capsule().fill(Deck.rgb(0x9e3114)).frame(width:1.8,height:61)
                .shadow(color:.black.opacity(0.2),radius:0.8,x:1,y:1)
                .rotationEffect(.degrees(-48+min(1,max(0,level))*96),anchor:.bottom)
                .offset(y:9).animation(.linear(duration:0.08),value:level)
            Circle().fill(Deck.rgb(0x30251a)).frame(width:30,height:30).offset(y:43)
            Circle().fill(Deck.rgb(0xbdab8d)).frame(width:5,height:5).offset(y:39)
        }
        .frame(width:128,height:84)
        .clipShape(RoundedRectangle(cornerRadius:3))
        .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(.black.opacity(0.33),lineWidth:2))
        .overlay(RoundedRectangle(cornerRadius:4).stroke(Deck.type,lineWidth:1).padding(-2))
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(ui("实时电平")).accessibilityValue("\(Int(level*100))%")
    }
}

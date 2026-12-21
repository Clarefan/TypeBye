// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import AppKit

private func rgb(_ hex:Int) -> Color {
    Color(.sRGB,red:Double(hex>>16)/255,green:Double(hex>>8 & 255)/255,blue:Double(hex & 255)/255)
}


struct AppMark: View {
    let compact: Bool
    private let base = RoundedRectangle(cornerRadius:190,style:.continuous)
    var body: some View {
        ZStack {
            ZStack {
                LinearGradient(colors:[rgb(0x5D6064),rgb(0x1C1C21),rgb(0x0E0E14)],startPoint:.topLeading,endPoint:.bottomTrailing)
                RadialGradient(colors:[.white.opacity(0.20),.clear],center:UnitPoint(x:0.24,y:-0.04),startRadius:0,endRadius:640)
                base.strokeBorder(LinearGradient(colors:[.white.opacity(0.55),.white.opacity(0.055),.white.opacity(0.14)],startPoint:.top,endPoint:.bottom),lineWidth:6)
            }.frame(width:824,height:824).clipShape(base)
                .shadow(color:.black.opacity(0.30),radius:16,y:14)
            ZStack {
                RoundedRectangle(cornerRadius:162,style:.continuous)
                    .fill(rgb(0x08090B))
                    .frame(width:732,height:728)
                    .shadow(color:.white.opacity(0.17),radius:2,y:4)
                RoundedRectangle(cornerRadius:155,style:.continuous)
                    .fill(LinearGradient(colors:[rgb(0xA1A3A9),rgb(0xF3F2EE),rgb(0x7C7A79),rgb(0xB7B6B4),rgb(0xA3A2A0)],startPoint:.leading,endPoint:.trailing))
                    .frame(width:698,height:687)
                    .offset(y:-4)
                RoundedRectangle(cornerRadius:139,style:.continuous)
                    .fill(LinearGradient(colors:[rgb(0xFFFFFF),rgb(0xF7F6F0),rgb(0xD7D5D1)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay(RoundedRectangle(cornerRadius:139,style:.continuous).strokeBorder(LinearGradient(colors:[.white,.white.opacity(0.32)],startPoint:.top,endPoint:.bottom),lineWidth:10))
                    .frame(width:658,height:608)
                    .offset(y:-35)
                    .shadow(color:.black.opacity(0.20),radius:10,y:8)
                Text("fn").font(.system(size:compact ? 366 : 310,weight:.semibold,design:.rounded))
                    .tracking(-15)
                    .foregroundStyle(rgb(0x202029))
                    .shadow(color:.white,radius:1,y:4)
                    .offset(x:-134,y:55)
                ZStack {
                    Circle().fill(LinearGradient(colors:[rgb(0x302922),rgb(0x918987)],startPoint:.top,endPoint:.bottom))
                        .shadow(color:.white,radius:2,y:5)
                    Circle().fill(LinearGradient(colors:[rgb(0xFFA96B),rgb(0xFF4706),rgb(0xF42200)],startPoint:.topLeading,endPoint:.bottomTrailing))
                        .padding(9).shadow(color:rgb(0xFF591C).opacity(0.54),radius:19)
                    Ellipse().fill(.white.opacity(0.58)).frame(width:44,height:18).offset(y:-26)
                }.frame(width:compact ? 132 : 105,height:compact ? 132 : 105).offset(x:197,y:-206)
            }
        }.frame(width:1024,height:1024)
    }
}

@MainActor func writeIcon() throws {
    let url = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
    try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
    for size in [16,32,128,256,512] {
        for scale in [1,2] {
            let renderer = ImageRenderer(content:AppMark(compact:size*scale<=32))
            renderer.scale = CGFloat(size*scale)/1024
            let rep = NSBitmapImageRep(cgImage:renderer.cgImage!)
            let suffix = scale == 2 ? "@2x" : ""
            try rep.representation(using:.png,properties:[:])!.write(to:url.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
        }
    }
}
try MainActor.assumeIsolated { try writeIcon() }

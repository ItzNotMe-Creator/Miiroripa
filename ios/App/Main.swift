import SwiftUI
import AVFoundation
import ReplayKit
import UIKit
@main struct MirrorFlow: App { var body: some Scene { WindowGroup { Home() } } }
struct Home: View {
 @State var code = ""
 @State var status = "Scan the QR code on your PC"
 @State var scan = false
 var body: some View { NavigationStack { VStack(alignment:.leading,spacing:24) {
 Image(systemName:"rectangle.on.rectangle").font(.system(size:60)).foregroundStyle(.indigo)
 Text("Your screen.\nOn the big screen.").font(.largeTitle.bold())
 Text(status).foregroundStyle(.secondary)
 Button("Scan pairing QR") { scan = true }.buttonStyle(.borderedProminent)
 TextField("Pairing code",text:$code).textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
 Button("Save pairing") { save() }
 Divider()
 Text("Start broadcast, then open Eufy.").font(.headline)
 BroadcastPicker().frame(width:60,height:60)
 Spacer()
 }.padding(28).navigationTitle("MirrorFlow").sheet(isPresented:$scan) { Scanner { value in code=value;scan=false;save() } } }.preferredColorScheme(.dark) }
 func save(){let p=code.split(separator:"#",maxSplits:1);guard p.count==2,let u=URL(string:String(p[0])),u.scheme=="http",u.path=="/frame",p[1].count==32,let d=UserDefaults(suiteName:"group.com.mirrorflow.local") else {status="Invalid pairing code";return};d.set(String(p[0]),forKey:"url");d.set(String(p[1]),forKey:"token");status="Paired. Start broadcast."}
}
struct BroadcastPicker:UIViewRepresentable {func makeUIView(context:Context)->RPSystemBroadcastPickerView {let v=RPSystemBroadcastPickerView();v.showsMicrophoneButton=false;return v};func updateUIView(_ v:RPSystemBroadcastPickerView,context:Context){}}
struct Scanner:UIViewControllerRepresentable {var callback:(String)->Void;func makeUIViewController(context:Context)->Camera {let c=Camera();c.callback=callback;return c};func updateUIViewController(_ c:Camera,context:Context){}}
final class Camera:UIViewController,AVCaptureMetadataOutputObjectsDelegate {
 let session=AVCaptureSession();var callback:((String)->Void)?;var preview:AVCaptureVideoPreviewLayer?;var sent=false
 override func viewDidLoad(){super.viewDidLoad();view.backgroundColor = .black;AVCaptureDevice.requestAccess(for:.video){ok in DispatchQueue.main.async{if ok {self.setup()}}}}
 func setup(){guard let device=AVCaptureDevice.default(for:.video),let input=try? AVCaptureDeviceInput(device:device),session.canAddInput(input) else{return};session.addInput(input);let output=AVCaptureMetadataOutput();guard session.canAddOutput(output) else{return};session.addOutput(output);output.setMetadataObjectsDelegate(self,queue:.main);output.metadataObjectTypes=[.qr];let p=AVCaptureVideoPreviewLayer(session:session);p.videoGravity = .resizeAspectFill;p.frame=view.bounds;view.layer.addSublayer(p);preview=p;DispatchQueue.global().async{self.session.startRunning()}}
 override func viewDidLayoutSubviews(){super.viewDidLayoutSubviews();preview?.frame=view.bounds}
 override func viewDidDisappear(_ animated:Bool){super.viewDidDisappear(animated);DispatchQueue.global().async{self.session.stopRunning()}}
 func metadataOutput(_ output:AVCaptureMetadataOutput,didOutput metadataObjects:[AVMetadataObject],from connection:AVCaptureConnection){guard !sent,let v=(metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else{return};sent=true;callback?(v)}
}
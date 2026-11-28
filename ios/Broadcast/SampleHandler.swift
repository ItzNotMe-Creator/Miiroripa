import ReplayKit
import CoreImage
import CoreMedia
import Foundation
import CoreGraphics
import ImageIO
import Network
final class SampleHandler:RPBroadcastSampleHandler {
 let context=CIContext(options:[.cacheIntermediates:false]);let lock=NSLock();var busy=false;var last=0.0;var endpoint:URL?;var token="";let session=URLSession(configuration:.ephemeral)
 private let pairingQueue=DispatchQueue(label:"mirrorflow.pairing.client")
 private var pairingConnection:NWConnection?
 private var pairingBytes=Data()
 private var pairingFinished=false
 override func broadcastStarted(withSetupInfo setupInfo:[String:NSObject]?) {
  let c=NWConnection(host:"127.0.0.1",port:48731,using:.tcp)
  pairingConnection=c
  c.stateUpdateHandler={ [weak self] state in
   guard let self=self else{return}
   if case .ready=state {self.readPairing(c)}
   if case .failed=state {self.pairingError()}
  }
  c.start(queue:pairingQueue)
  pairingQueue.asyncAfter(deadline:.now()+5){[weak self] in if self?.pairingFinished==false {self?.pairingError()} }
 }
 private func readPairing(_ c:NWConnection) {
  c.receive(minimumIncompleteLength:1,maximumLength:512){[weak self] data,_,complete,error in
   guard let self=self,!self.pairingFinished else{return}
   if let data=data {self.pairingBytes.append(data)}
   if self.pairingBytes.count>512 {self.pairingError();return}
   if let end=self.pairingBytes.firstIndex(of:10) {
    let code=String(decoding:self.pairingBytes.prefix(upTo:end),as:UTF8.self)
    let p=code.split(separator:"#",maxSplits:1)
    guard p.count==2,let u=URL(string:String(p[0])),u.scheme=="http",u.path=="/frame",u.host != nil,u.port != nil,p[1].count==32 else{self.pairingError();return}
    self.lock.lock();self.endpoint=u;self.token=String(p[1]);self.lock.unlock()
    self.pairingFinished=true;c.cancel();return
   }
   if complete || error != nil {self.pairingError()} else {self.readPairing(c)}
  }
 }
 private func pairingError() {
  guard !pairingFinished else{return};pairingFinished=true;pairingConnection?.cancel()
  finishBroadcastWithError(NSError(domain:"MirrorFlow",code:2,userInfo:[NSLocalizedDescriptionKey:"Open MirrorFlow, scan the QR, and start broadcast from inside the app."]))
 }
 override func processSampleBuffer(_ sampleBuffer:CMSampleBuffer,with sampleBufferType:RPSampleBufferType){guard sampleBufferType == .video,let buffer=CMSampleBufferGetImageBuffer(sampleBuffer) else{return};let now=ProcessInfo.processInfo.systemUptime;lock.lock();guard let endpoint=endpoint else{lock.unlock();return};let token=self.token;if busy || now-last<0.1 {lock.unlock();return};busy=true;last=now;lock.unlock();var image=CIImage(cvPixelBuffer:buffer);if let orientation=CMGetAttachment(sampleBuffer,key:RPVideoSampleOrientationKey as CFString,attachmentModeOut:nil) as? NSNumber {image=image.oriented(forExifOrientation:orientation.int32Value)};let scale=min(1,960/max(image.extent.width,image.extent.height));image=image.transformed(by:CGAffineTransform(scaleX:scale,y:scale));guard let data=context.jpegRepresentation(of:image,colorSpace:CGColorSpaceCreateDeviceRGB(),options:[CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.65]) else{done();return};var req=URLRequest(url:endpoint,timeoutInterval:2);req.httpMethod="POST";req.setValue("Bearer "+token,forHTTPHeaderField:"Authorization");req.setValue("image/jpeg",forHTTPHeaderField:"Content-Type");req.httpBody=data;session.dataTask(with:req){[weak self] _,_,_ in self?.done()}.resume()}
 func done(){lock.lock();busy=false;lock.unlock()}
 override func broadcastFinished(){pairingConnection?.cancel();session.invalidateAndCancel()}
}
import ReplayKit
import CoreImage
import CoreMedia
import Foundation
import CoreGraphics
import ImageIO
final class SampleHandler:RPBroadcastSampleHandler {
 let context=CIContext(options:[.cacheIntermediates:false]);let lock=NSLock();var busy=false;var last=0.0;var endpoint:URL?;var token="";let session=URLSession(configuration:.ephemeral)
 override func broadcastStarted(withSetupInfo setupInfo:[String:NSObject]?){let d=UserDefaults(suiteName:"group.com.mirrorflow.local");endpoint=d?.string(forKey:"url").flatMap{URL(string:$0)};token=d?.string(forKey:"token") ?? "";if endpoint==nil || token.isEmpty {finishBroadcastWithError(NSError(domain:"MirrorFlow",code:1,userInfo:[NSLocalizedDescriptionKey:"Pair your PC before broadcasting."]))}}
 override func processSampleBuffer(_ sampleBuffer:CMSampleBuffer,with sampleBufferType:RPSampleBufferType){guard sampleBufferType == .video,let endpoint=endpoint,let buffer=CMSampleBufferGetImageBuffer(sampleBuffer) else{return};let now=ProcessInfo.processInfo.systemUptime;lock.lock();if busy || now-last<0.1 {lock.unlock();return};busy=true;last=now;lock.unlock();var image=CIImage(cvPixelBuffer:buffer);if let orientation=CMGetAttachment(sampleBuffer,key:RPVideoSampleOrientationKey as CFString,attachmentModeOut:nil) as? NSNumber {image=image.oriented(forExifOrientation:orientation.int32Value)};let scale=min(1,960/max(image.extent.width,image.extent.height));image=image.transformed(by:CGAffineTransform(scaleX:scale,y:scale));guard let data=context.jpegRepresentation(of:image,colorSpace:CGColorSpaceCreateDeviceRGB(),options:[CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.65]) else{done();return};var req=URLRequest(url:endpoint,timeoutInterval:2);req.httpMethod="POST";req.setValue("Bearer "+token,forHTTPHeaderField:"Authorization");req.setValue("image/jpeg",forHTTPHeaderField:"Content-Type");req.httpBody=data;session.dataTask(with:req){[weak self] _,_,_ in self?.done()}.resume()}
 func done(){lock.lock();busy=false;lock.unlock()}
 override func broadcastFinished(){session.invalidateAndCancel()}
}
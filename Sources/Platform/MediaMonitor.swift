import AppKit
import Foundation
import CoreAudio
import QuartzCore
import Carbon

enum MediaChoice:Int,CaseIterable {
    case automatic, music, video, off
    var title:String {
        switch self {
        case .automatic:return "自动判断"
        case .music:return "一直听歌"
        case .video:return "一直陪看"
        case .off:return "关闭媒体动作"
        }
    }
    var forced:MediaScene? {
        switch self {case .automatic:return nil;case .music:return .music;case .video:return .video;case .off:return .quiet}
    }
}

enum SourceKind:Hashable {
    case apple, spotify, music, shortVideo, movie, browser, unknown
    static func identify(_ raw:String)->SourceKind {
        let id=raw.lowercased()
        func matches(_ prefixes:[String])->Bool {
            prefixes.contains{id==$0 || id.hasPrefix($0+".") || id.hasPrefix($0+"-")}
        }
        if matches(["com.apple.music","com.apple.itunes"]){return .apple}
        if matches(["com.spotify.client","com.spotify.spotify"]){return .spotify}
        if matches(["com.soda.music","com.netease.163music","com.netease.cloudmusic","com.tencent.qqmusicmac","com.tencent.qqmusic","com.kugou.kugoumac","com.kugou.mac","com.apple.podcasts","com.tidal.desktop","com.tidal.tidal","com.apple.afplay","afplay","com.amazon.music","com.audirvana","io.bluprint.foobar2000","com.roonlabs.roon","com.qobuz","com.ciderapp.cider","com.coppertino.vox","com.apple.logic10","com.apple.garageband10","com.colliderli.audify"]) {return .music}
        if matches(["com.bytedance.douyin.desktop","com.ss.iphone.ugc.aweme","com.ss.iphone.ugc.tiktok","com.kuaishou","com.xingin.discover"]){return .shortVideo}
        if matches(["com.apple.quicktimeplayerx","com.colliderli.iina","org.videolan.vlc","com.apple.tv","com.amazon.aiv.aivapp","com.bilibili.bilibilimac","tv.danmaku.bili","tv.bilibili.bili","com.tencent.tenvideo","com.tencent.qqvideo","com.youku.mac","com.iqiyi.player","com.iqiyi.mac","io.mpv","com.movist.movist","com.netease.163video","com.netflix.netflix"]){return .movie}
        if matches(["com.apple.safari","com.apple.webkit","com.google.chrome","org.chromium.chromium","com.microsoft.edgemac","org.mozilla.firefox","com.brave.browser","com.operasoftware.opera","company.thebrowser.browser","com.vivaldi.vivaldi","app.zen-browser.zen","com.openai.atlas","com.openai.chatgpt.atlas","company.thebrowser.dia"]) {return .browser}
        return .unknown
    }
    var viewing:Bool {self == .shortVideo || self == .movie || self == .browser}
}

struct MediaSample {
    var outputs=Set<SourceKind>()
    var front=SourceKind.unknown
    var apple:Bool?
    var spotify:Bool?
    var explicitMusic:Bool {apple==true || spotify==true}
    var music:Bool {
        (apple ?? outputs.contains(.apple)) || (spotify ?? outputs.contains(.spotify)) || outputs.contains(.music)
    }
    var foregroundVideo:Bool {front.viewing && outputs.contains(front)}
    var desired:MediaScene {
        if foregroundVideo {return .video}
        if music {return .music}
        if outputs.contains(.shortVideo) || outputs.contains(.movie) || outputs.contains(.browser) {return .video}
        return .quiet
    }
}
struct PlaybackFilter {
    private(set) var current=MediaScene.quiet
    private var target=MediaScene.quiet
    private var since=0.0
    private var wasConfirmed=false
    mutating func push(_ sample:MediaSample,now:Double)->MediaScene {
        let value=sample.desired
        if value != target {target=value;since=now}
        let definiteStop = current == .music && value == .quiet &&
            (wasConfirmed || sample.apple==false || sample.spotify==false)
        // A movie player can keep its output device running for several
        // seconds after pausing. Once it really goes quiet, allow two polls
        // for a buffering gap. Retain the longer bridge between music tracks.
        let delay:Double=value == .quiet ? (current == .video ? 1.35:5):3
        if current != value && (definiteStop || (value == .music && sample.explicitMusic) || now-since>=delay) {
            current=value
        }
        if current == .music {wasConfirmed=sample.explicitMusic}
        else {wasConfirmed=false}
        return current
    }
}
enum AudioActivity {
    static func activeKinds()->Set<SourceKind> {
        var active=Set<SourceKind>()
        if #available(macOS 15.0,*),let sources=try? AudioHardwareSystem.shared.processes {
            for process in sources {
                guard (try? process.isRunningOutput)==true,let pid=try? process.pid,pid>0,pid != getpid() else{continue}
                var kind=SourceKind.identify((try? process.bundleID) ?? "")
                if kind == .unknown {
                    if let id=NSRunningApplication(processIdentifier:pid)?.bundleIdentifier {kind=SourceKind.identify(id)}
                    if kind == .unknown && isAudioFilePlayer(pid) != 0 {kind = .music}
                }
                if kind != .unknown {active.insert(kind)}
            }
        } else {
            let buffer=UnsafeMutablePointer<UInt32>.allocate(capacity:512)
            defer {buffer.deallocate()}
            let n=mediaOutputs(buffer,512)
            for i in 0..<Int(n) {
                let pid=Int32(bitPattern:buffer[i])
                if pid==getpid() {continue}
                let raw=NSRunningApplication(processIdentifier:pid)?.bundleIdentifier ?? ""
                let kind=SourceKind.identify(raw)
                if kind != .unknown {active.insert(kind)}
                else if isAudioFilePlayer(pid) != 0 {active.insert(.music)}
            }
        }
        return active
    }
}
// The only property requested via Apple Events is the player state. Address
// a running PID, so checking the state can never start or activate Music.
enum MusicState {
    static func code(_ v:String)->UInt32 {v.utf8.reduce(0){($0<<8)|UInt32($1)}}
    static func read(_ pid:pid_t,ask:Bool)->Bool? {
        let address=NSAppleEventDescriptor(processIdentifier:pid)
        let auth=AEDeterminePermissionToAutomateTarget(address.aeDesc,code("core"),code("getd"),ask)
        guard auth==noErr else{return nil}
        let get=NSAppleEventDescriptor(eventClass:code("core"),eventID:code("getd"),targetDescriptor:address,returnID:AEReturnID(kAutoGenerateReturnID),transactionID:AETransactionID(kAnyTransactionID))
        let ref=NSAppleEventDescriptor.record()
        ref.setDescriptor(NSAppleEventDescriptor(typeCode:code("prop")),forKeyword:code("want"))
        ref.setDescriptor(NSAppleEventDescriptor(enumCode:code("prop")),forKeyword:code("form"))
        ref.setDescriptor(NSAppleEventDescriptor(typeCode:code("pPlS")),forKeyword:code("seld"))
        ref.setDescriptor(NSAppleEventDescriptor.null(),forKeyword:code("from"))
        guard let spec=ref.coerce(toDescriptorType:code("obj ")) else{return nil}
        get.setParam(spec,forKeyword:code("----"))
        guard let reply=try? get.sendEvent(options:[.waitForReply,.neverInteract],timeout:0.38),
              let state=reply.paramDescriptor(forKeyword:code("----")) else{return nil}
        switch state.enumCodeValue {
        case code("kPSP"):return true
        case code("kPSS"),code("kPSp"):return false
        default:return nil
        }
    }
}
final class MediaMonitor {
    private(set) var detected=MediaScene.quiet
    private(set) var front=SourceKind.unknown
    private var filter=PlaybackFilter()
    private var observers=[NSObjectProtocol]()
    private var pulse:Timer?
    private var ticket=0
    private var pending=false
    private var appleHint:Bool?,spotifyHint:Bool?
    private var appleStamp=0.0,spotifyStamp=0.0
    private var onUpdate:((MediaScene)->Void)?
    private let queue=DispatchQueue(label:"io.github.fengli-ai.NaiwaPet.player-state",qos:.utility)
    var useMusicState=false
    var running:Bool {pulse != nil}
    private(set) var explicitAvailable=false
    private(set) var hasCheckedDirectState=false
    static var musicPID:pid_t? {NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.Music").first(where:{!$0.isTerminated})?.processIdentifier}
    func requestState(_ end:@escaping(Bool)->Void) {
        guard let pid=Self.musicPID else{end(false);return}
        queue.async { [weak self] in
            let response=MusicState.read(pid,ask:true)
            DispatchQueue.main.async { [weak self] in
                self?.explicitAvailable=response != nil
                self?.useMusicState=response != nil;end(response != nil)
            }
        }
    }
    func start(_ callback:@escaping(MediaScene)->Void) {
        stop();onUpdate=callback
        let nc=DistributedNotificationCenter.default()
        for (name,kind) in [("com.apple.Music.playerInfo",SourceKind.apple),("com.spotify.client.PlaybackStateChanged",.spotify)] {
            let token=nc.addObserver(forName:Notification.Name(name),object:nil,queue:.main) { [weak self] note in
                guard let self=self,self.running,let raw=note.userInfo?["Player State"] as? String else{return}
                let value=raw.lowercased()
                guard ["playing","paused","stopped"].contains(value) else{return}
                let stamp=CACurrentMediaTime()
                if kind == .apple { self.appleHint=value=="playing";self.appleStamp=stamp }
                else {self.spotifyHint=value=="playing";self.spotifyStamp=stamp}
                self.poll()
            }
            observers.append(token)
        }
        let t=Timer(timeInterval:0.76,repeats:true) { [weak self] _ in self?.poll() }
        t.tolerance=0.09;RunLoop.main.add(t,forMode:.common)
        pulse=t;poll()
    }
    func stop(){
        ticket+=1;pending=false;explicitAvailable=false;hasCheckedDirectState=false
        pulse?.invalidate();pulse=nil
        observers.forEach {DistributedNotificationCenter.default().removeObserver($0)}
        observers.removeAll();onUpdate=nil
        appleHint=nil;spotifyHint=nil;filter=PlaybackFilter();detected = .quiet;front = .unknown
    }
    deinit {stop()}
    private func poll() {
        guard running && !pending else{return}
        pending=true
        let key=ticket
        let frontRole=SourceKind.identify(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "")
        let apple=Self.musicPID
        let direct=useMusicState
        queue.async { [weak self] in
            let kinds=AudioActivity.activeKinds()
            let value:Bool?=direct ? apple.flatMap{MusicState.read($0,ask:false)}:nil
            DispatchQueue.main.async { [weak self] in
                guard let self=self,self.running,self.ticket==key else{return}
                self.pending=false;self.front=frontRole
                let t=CACurrentMediaTime()
                self.explicitAvailable=value != nil
                self.hasCheckedDirectState=direct && apple != nil
                // State notifications can be missed when a player exits. Never
                // leave an old "playing" signal active indefinitely.
                let ah=apple != nil && t-self.appleStamp<10 ? self.appleHint:nil
                let sh=t-self.spotifyStamp<10 ? self.spotifyHint:nil
                let sample=MediaSample(outputs:kinds,front:frontRole,apple:value ?? ah,spotify:sh)
                self.detected=self.filter.push(sample,now:t)
                self.onUpdate?(self.detected)
            }
        }
    }
}

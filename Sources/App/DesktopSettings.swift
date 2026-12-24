import AppKit
import CoreGraphics
import QuartzCore

// Test runs have a private, in-memory preference store. Even tests which
// exercise a cold start must never adopt or overwrite desktop preferences.
final class PetPreferences {
    private let user:UserDefaults?
    private var scratch=[String:Any]()
    init(isolated:Bool) {user=isolated ? nil:UserDefaults.standard}
    func set(_ value:Any,forKey key:String) {
        if let user=user {user.set(value,forKey:key)}
        else {scratch[key]=value}
    }
    func get(_ key:String)->Any? {user?.object(forKey:key) ?? scratch[key]}
    // Launch-test fixtures contain synthetic preferences, never the user's domain.
    func fixture()throws->Data {
        precondition(user==nil)
        return try PropertyListSerialization.data(fromPropertyList:scratch,format:.binary,options:0)
    }
    func loadFixture(_ data:Data)throws {
        precondition(user==nil)
        guard let set=try PropertyListSerialization.propertyList(from:data,options:[],format:nil) as? [String:Any] else {
            throw CocoaError(.propertyListReadCorrupt)
        }
        scratch=set
    }
    func integer(forKey key:String)->Int {(get(key) as? NSNumber)?.intValue ?? 0}
    func bool(forKey key:String)->Bool {(get(key) as? NSNumber)?.boolValue ?? false}
    func string(forKey key:String)->String? {get(key) as? String}
    // A saved false is an explicit choice. A new installation prefers key zones.
    var resumeMode:Mode {
        if let value=get("askedToFollow") as? NSNumber {return value.boolValue ? .live:.beat}
        if let stored=string(forKey:"mode"),let raw=Int(stored),let mode=Mode(rawValue:raw),
           [.beat,.demo,.slow].contains(mode) {return .beat}
        return .live
    }
    private var currentBuild:String {
        Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "local"
    }
    func needsWelcome(inputAllowed:Bool)->Bool {
        guard resumeMode == .live else{return false}
        let seen=bool(forKey:"permissionGuideSeen")
        if inputAllowed {return !seen && get("askedToFollow")==nil}
        // The old Boolean referred to any previous release. In particular a
        // replacement ad-hoc binary can lose access under the same bundle ID.
        return !seen || string(forKey:"inputGuideBuild") != currentBuild ||
            bool(forKey:"hadLiveConnection")
    }
    func presentedGuide(inputAllowed:Bool) {
        set(true,forKey:"permissionGuideSeen")
        set(currentBuild,forKey:"inputGuideBuild")
        if !inputAllowed {set(false,forKey:"hadLiveConnection")}
    }
    var initialMode:Mode {bool(forKey:"paused") || string(forKey:"mode")==String(Mode.rest.rawValue) ? .rest:resumeMode}
}

struct Placement {
    let display:String
    let x,y:CGFloat
    init(display:String,box:CGRect,visible:CGRect) {
        self.display=display
        x=clamp((box.minX-visible.minX)/max(1,visible.width-box.width))
        y=clamp((box.minY-visible.minY)/max(1,visible.height-box.height))
    }
    init?(_ value:Any?) {
        guard let record=value as? [String:Any],let id=record["screen"] as? String,
              !id.isEmpty,let u=record["x"] as? NSNumber,let v=record["y"] as? NSNumber,
              u.doubleValue.isFinite,v.doubleValue.isFinite else{return nil}
        display=id;x=clamp(CGFloat(u.doubleValue));y=clamp(CGFloat(v.doubleValue))
    }
    var value:[String:Any] {["screen":display,"x":Double(x),"y":Double(y)]}
    func frame(in screen:CGRect,size:CGSize)->CGRect {
        let dx=max(0,screen.width-size.width),dy=max(0,screen.height-size.height)
        return CGRect(origin:pt(screen.minX+min(dx,(x*dx).rounded()),screen.minY+min(dy,(y*dy).rounded())),size:size)
    }
}

extension NSScreen {
    var petDisplayID:String {
        guard let number=deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else{return localizedName}
        if let ref=CGDisplayCreateUUIDFromDisplayID(CGDirectDisplayID(number.uint32Value)) {
            return CFUUIDCreateString(nil,ref.takeRetainedValue()) as String
        }
        return "display-\(number)"
    }
}

enum KeyboardStatus {case idle,waiting,reconnecting,connected}

extension Desktop {
    func loadPreferences() {
        size=Self.preferredSize(defaults.integer(forKey:"size"))
        mediaChoice=MediaChoice(rawValue:defaults.integer(forKey:"mediaChoice")) ?? .automatic
        media.useMusicState=defaults.bool(forKey:"readMusic")
        pinned = !defaults.bool(forKey:"unpinned")
        mouseEnabled = !defaults.bool(forKey:"ignoreMouse")
        wantsLive=defaults.resumeMode == .live
        followLid = !defaults.bool(forKey:"fixedLid")
        if !followLid, let n=defaults.get("lid") as? NSNumber {
            preset=clamp(CGFloat(n.intValue),0,135)
        }
        previous=defaults.resumeMode
        if defaults.initialMode == .rest {
            let last=(defaults.get("pausedAngle") as? NSNumber)?.doubleValue
            let angle=clamp(CGFloat(last ?? (followLid ? 108:Double(preset))),0,135)
            pilot.angle=angle;pilot.targetAngle=angle
        } else if !followLid {
            pilot.angle=preset;pilot.targetAngle=preset
        }
    }
    func savePlacement() {
        guard let s=panel.screen else{return}
        remember(Placement(display:s.petDisplayID,box:panel.frame,visible:s.visibleFrame).value,"placement")
    }
    func startupFrame()->CGRect {
        guard let p=Placement(defaults.get("placement")),
              let s=NSScreen.screens.first(where:{$0.petDisplayID==p.display}) else{return corner()}
        return p.frame(in:s.visibleFrame,size:corner(s).size)
    }
    func screensChanged() {
        guard panel != nil else{return}
        fullScreen.recheck()
        pet.cancelGestures()
        if pilot.director.dragged {carry(.zero,ended:true)}
        if defaults.get("placement") != nil {
            panel.setFrame(startupFrame(),display:!blocked)
        } else {
            constrain()
        }
        if let t=trial,let s=t.screen ?? panel.screen ?? NSScreen.main {
            t.fit(to:s.visibleFrame,center:false)
        }
        if let guide=permissionGuide,let s=guide.screen ?? panel.screen ?? NSScreen.main {
            guide.fit(to:s.visibleFrame,center:false)
        }
        dismissTip()
    }
    func updateFollowPreference(_ follow:Bool,keepTrial:Bool=false) {
        wantsLive=follow;previous=follow ? .live:.beat
        remember(follow,"askedToFollow")
        remember(String(previous.rawValue),"mode")
        if !follow {welcomePending=false}
        if trial != nil {
            if priorToTrial != .rest {priorToTrial=previous}
            if keepTrial {updateTrialPermissions()} else {trial?.close()}
        } else if pilot.mode == .rest {
            setTooltip()
        } else if pilot.mode.observes && !blocked {
            refreshKeyboard(CACurrentMediaTime(),force:true)
            setTooltip()
        } else {
            switchTo(previous)
        }
    }
    func stopKeyboard() {
        zones.close();coarse.reset();keyboardStatus = .idle
        retryDelay=2;permissionCheck=0
    }
    // Never reset the action clock, user preference or player when an event
    // tap drops. Failed opens back off, checking permission separately.
    func refreshKeyboard(_ now:Double,force:Bool=false,disconnected:Bool=false) {
        guard pilot.mode.observes,!blocked,observing else{return}
        guard force || now>=permissionCheck else{return}
        let old=keyboardStatus
        let mode=pilot.mode
        if !wantsLive {
            if zones.listening || keyboardStatus != .idle {stopKeyboard()}
            pilot.mode = .beat
            permissionCheck = .infinity
        } else if !zones.permitted {
            if old != .waiting || zones.listening {zones.close()}
            keyboardStatus = .waiting
            if let guide=permissionGuide,old == .connected {
                guide.recovering=true;guide.sentInput=false
                guide.inputOpenFailed=false;guide.repairFailed=false
                defaults.presentedGuide(inputAllowed:false)
            }
            pilot.mode = .beat;permissionCheck=now+2;retryDelay=2
        } else if !disconnected && (zones.listening || zones.open()) {
            keyboardStatus = .connected;pilot.mode = .live
            if old != .connected && !defaults.bool(forKey:"hadLiveConnection") {
                remember(true,"hadLiveConnection")
            }
            retryDelay=2;permissionCheck=now+2
        } else {
            zones.close();keyboardStatus = .reconnecting;pilot.mode = .beat
            permissionCheck=now+retryDelay
            retryDelay=min(30,retryDelay*2)
        }
        if pilot.mode != mode {coarse.reset()}
        if keyboardStatus != old || pilot.mode != mode {setTooltip()}
    }
    func stopObservers() {
        observing=false
        media.stop();signals.stop();stopKeyboard()
    }
    func refreshObservers(_ now:Double) {
        let shouldRun = !blocked && pilot.mode.observes && pilot.readyForInput
        guard shouldRun != observing else{return}
        if shouldRun {
            observing=true
            refreshKeyboard(now,force:true)
            updateMedia()
            if !test {
                signals.start { [weak self] cue,night,saving in
                    guard let self=self,self.observing,!self.blocked,self.pilot.readyForInput else{return}
                    self.pilot.director.systemCue(cue,CACurrentMediaTime(),open:true,night:night,lowPower:saving)
                    if cue != nil {self.wantFrame()}
                }
            }
        } else {
            stopObservers()
            pilot.director.setScene(.quiet,now)
        }
        setTooltip()
    }
}

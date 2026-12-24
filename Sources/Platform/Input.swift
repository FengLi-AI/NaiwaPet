import AppKit
import CoreGraphics
import Carbon.HIToolbox

protocol KeyboardSource: AnyObject {
    var deliver:((Zone)->Void)? {get set}
    var unavailable:(()->Void)? {get set}
    var permitted:Bool {get}
    var secure:Bool {get}
    var listening:Bool {get}
    func open()->Bool
    func close()
}

// Optional input path. The callback never asks for characters or a keyboard
// layout. Only an anonymous position survives the synchronous conversion.
final class RegionInput:KeyboardSource {
    var permitted:Bool {CGPreflightListenEventAccess()}
    var secure:Bool {IsSecureEventInputEnabled()}
    var deliver:((Zone)->Void)?
    var unavailable:(()->Void)?
    private var generation=0
    private var port:CFMachPort?
    private var source:CFRunLoopSource?
    var listening:Bool {port.map{CFMachPortIsValid($0) && CGEvent.tapIsEnabled(tap:$0)} ?? false}
    static func position(of event:CGEvent)->Zone? {
        guard event.type == .keyDown && event.getIntegerValueField(.keyboardEventAutorepeat)==0 else{return nil}
        let physical=UInt16(truncatingIfNeeded:event.getIntegerValueField(.keyboardEventKeycode))
        return Zone.physical(physical)
    }
    func close() {
        generation+=1
        if let s=source {CFRunLoopRemoveSource(CFRunLoopGetMain(),s,.commonModes)}
        if let p=port {CGEvent.tapEnable(tap:p,enable:false);CFMachPortInvalidate(p)}
        source=nil;port=nil
    }
    deinit {close()}
    func open()->Bool {
        close()
        guard CGPreflightListenEventAccess() else {return false}
        let mask:CGEventMask=1 << CGEventType.keyDown.rawValue
        let context=Unmanaged.passUnretained(self).toOpaque()
        guard let tap=CGEvent.tapCreate(tap:.cgSessionEventTap,place:.tailAppendEventTap,
            options:.listenOnly,eventsOfInterest:mask,callback:{ _,kind,event,info in
                if let info=info {
                    let sink=Unmanaged<RegionInput>.fromOpaque(info).takeUnretainedValue()
                    if kind == .tapDisabledByTimeout {
                        if let port=sink.port,CGPreflightListenEventAccess() {CGEvent.tapEnable(tap:port,enable:true)}
                    } else if kind == .tapDisabledByUserInput {
                        let session=sink.generation
                        DispatchQueue.main.async { [weak sink] in
                            guard let sink=sink,sink.generation==session else{return}
                            sink.unavailable?()
                        }
                    } else if kind == .keyDown && !IsSecureEventInputEnabled() {
                        if let zone=RegionInput.position(of:event) {
                            sink.deliver?(zone)
                        }
                    }
                }
                return Unmanaged.passUnretained(event)
            },userInfo:context) else {return false}
        guard let s=CFMachPortCreateRunLoopSource(nil,tap,0) else {CFMachPortInvalidate(tap);return false}
        port=tap;source=s
        CFRunLoopAddSource(CFRunLoopGetMain(),s,.commonModes)
        CGEvent.tapEnable(tap:tap,enable:true)
        return CGEvent.tapIsEnabled(tap:tap)
    }
}
struct CoarseInput {
    private var counter:UInt32?
    private var sampleTime=0.0
    // Aggregate mode observes a counter only. Discard discontinuities, long
    // stalls and both sides of secure input instead of replaying old activity.
    mutating func beatCount(_ total:UInt32,at t:Double,secure:Bool)->Int {
        defer {counter=secure ? nil:total;sampleTime=t}
        guard !secure,let old=counter,t>=sampleTime,t-sampleTime<=0.5 else{return 0}
        let delta=total &- old
        return delta<=10 ? Int(delta):0
    }
    var last:NSPoint?
    var clicks:UInt32?
    var scrolls:UInt32?
    mutating func reset(){self=CoarseInput()}
    mutating func check(_ t:Double,pilot:inout Pilot,pointer:Bool,overPet:Bool,swipe:Bool=false) {
        guard !pilot.director.dragged else {reset();return}
        let rolls=CGEventSource.counterForEventType(.combinedSessionState,eventType:.scrollWheel)
        if let last=scrolls,last != rolls {
            if swipe && pilot.director.scene == .video {pilot.director.itemChanged(t)}
            else {pilot.director.activity(t)}
        }
        scrolls=rolls
        if pilot.mode == .beat {
            let n=CGEventSource.counterForEventType(.combinedSessionState,eventType:.keyDown)
            let hits=beatCount(n,at:t,secure:IsSecureEventInputEnabled())
            if hits>0 {pilot.plainTap(t,hits:hits)}
        }
        let location=NSEvent.mouseLocation
        let n=CGEventSource.counterForEventType(.combinedSessionState,eventType:.leftMouseDown)
        defer {last=location;clicks=n}
        guard let old=last,let total=clicks else{return}
        let clicked=total != n
        let travel=hypot(old.x-location.x,old.y-location.y)
        if travel > 0.55 || clicked {
            guard pointer && !overPet else{if !overPet {pilot.director.activity(t)};return}
            guard let f=NSScreen.screens.first(where:{$0.frame.contains(location)})?.frame else{return}
            let u=(location.x-f.midX)/max(1,f.width*0.5)
            let v=(f.midY-location.y)/max(1,f.height*0.5)
            pilot.mouse(pt(clamp(u,-1,1),clamp(v,-1,1)),t,clicked:clicked,travel:travel)
        }
    }
}

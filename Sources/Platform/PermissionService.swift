import AppKit
import CoreGraphics

enum PrivacyPane:String {
    case keyboard = "Privacy_ListenEvent"
    case automation = "Privacy_Automation"
}

// The guide is inert until the user chooses an action. Desktop checks inject a
// separate implementation so they never issue real authorization requests.
protocol PermissionService:AnyObject {
    var musicRunning:Bool {get}
    var settingsFrame:CGRect? {get}
    func requestInput()
    func confirmRepair(for window:NSWindow,completion:@escaping(Bool)->Void)
    func resetInput(_ completion:@escaping(Bool)->Void)
    func openSettings(_ pane:PrivacyPane)->Bool
    func launchMusic(_ completion:@escaping(Bool)->Void)
    func requestMusic(_ media:MediaMonitor,completion:@escaping(Bool)->Void)
}

final class SystemPermissions:PermissionService {
    var musicRunning:Bool {MediaMonitor.musicPID != nil}
    // Match only the frontmost System Settings window's geometry. No screen
    // recording, accessibility permission, window titles or UI scripting.
    var settingsFrame:CGRect? {
        guard let app=NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier=="com.apple.systempreferences",
              let top=NSScreen.screens.first?.frame.maxY,
              let windows=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],
                                                     kCGNullWindowID) as? [[String:Any]] else{return nil}
        for row in windows {
            guard (row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value==app.processIdentifier,
                  (row[kCGWindowLayer as String] as? NSNumber)?.intValue==0,
                  let bounds=row[kCGWindowBounds as String] as? NSDictionary,
                  let r=CGRect(dictionaryRepresentation:bounds),r.width>=400,r.height>=240 else{continue}
            return CGRect(x:r.minX,y:top-r.maxY,width:r.width,height:r.height)
        }
        return nil
    }
    func requestInput() {
        if !CGPreflightListenEventAccess() {_=CGRequestListenEventAccess()}
    }
    func confirmRepair(for window:NSWindow,completion:@escaping(Bool)->Void) {
        let alert=NSAlert()
        alert.messageText="重新申请奶蛙的输入监控权限？"
        alert.informativeText="如果开关已打开却未接通，会清除「奶蛙桌宠」的旧输入监控记录并重新申请。其他应用和权限不受影响。请在系统提示中亲自允许，必要时退出并重新打开奶蛙。"
        alert.addButton(withTitle:"取消")
        alert.addButton(withTitle:"重置并重新申请")
        alert.beginSheetModal(for:window) { response in completion(response == .alertSecondButtonReturn) }
    }
    func resetInput(_ completion:@escaping(Bool)->Void) {
        // Never accept identifiers from arguments, preferences or links. Only
        // the consent sheet in the running app can reach this operation.
        let identifier="io.github.fengli-ai.NaiwaPet"
        guard Bundle.main.bundleIdentifier==identifier,!CGPreflightListenEventAccess() else{
            completion(false);return
        }
        let task=Process()
        task.executableURL=URL(fileURLWithPath:"/usr/bin/tccutil")
        task.arguments=["reset","ListenEvent",identifier]
        task.terminationHandler={ process in
            let ok=process.terminationReason == .exit && process.terminationStatus==0
            DispatchQueue.main.async {completion(ok)}
        }
        do {try task.run()} catch {completion(false)}
    }
    func openSettings(_ pane:PrivacyPane)->Bool {
        let root="x-apple.systempreferences:com.apple.preference.security"
        // Settings URLs can change across macOS versions. The guide keeps
        // the manual route visible even if the pane cannot be selected.
        for route in [root+"?"+pane.rawValue,root] {
            if let url=URL(string:route),NSWorkspace.shared.open(url) {return true}
        }
        return false
    }
    func launchMusic(_ completion:@escaping(Bool)->Void) {
        guard let url=NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.apple.Music") else {
            completion(false);return
        }
        let config=NSWorkspace.OpenConfiguration()
        config.activates=false
        NSWorkspace.shared.openApplication(at:url,configuration:config) { app,error in
            DispatchQueue.main.async {completion(app != nil && error==nil)}
        }
    }
    func requestMusic(_ media:MediaMonitor,completion:@escaping(Bool)->Void) {
        media.requestState(completion)
    }
}

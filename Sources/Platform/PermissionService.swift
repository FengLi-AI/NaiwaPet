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
    func requestInput()
    func openSettings(_ pane:PrivacyPane)->Bool
    func launchMusic(_ completion:@escaping(Bool)->Void)
    func requestMusic(_ media:MediaMonitor,completion:@escaping(Bool)->Void)
}

final class SystemPermissions:PermissionService {
    var musicRunning:Bool {MediaMonitor.musicPID != nil}
    func requestInput() {
        if !CGPreflightListenEventAccess() {_=CGRequestListenEventAccess()}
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

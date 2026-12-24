import AppKit

// No TCC calls, application launches or changes to the real system settings.
final class LocalPermissions:PermissionService {
    var settingsFrame:CGRect?
    var musicRunning=false
    var allowLaunch=true
    var accessible=true
    var grantMusic=false
    var requested=0
    var acceptRepair=false,resetOK=true
    var confirmations=0,resets=0
    var onConfirmation:(()->Void)?
    func confirmRepair(for window:NSWindow,completion:@escaping(Bool)->Void) {
        confirmations+=1;onConfirmation?();completion(acceptRepair)
    }
    func resetInput(_ completion:@escaping(Bool)->Void) {resets+=1;completion(resetOK)}
    var panes=[PrivacyPane]()
    var launched=0,askedMusic=0
    func requestInput(){requested+=1}
    func openSettings(_ pane:PrivacyPane)->Bool {panes.append(pane);return accessible}
    func launchMusic(_ completion:@escaping(Bool)->Void) {
        launched+=1;musicRunning=allowLaunch;completion(musicRunning)
    }
    func requestMusic(_ media:MediaMonitor,completion:@escaping(Bool)->Void) {
        askedMusic+=1;completion(grantMusic)
    }
}

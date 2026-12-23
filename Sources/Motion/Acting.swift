import Foundation
import CoreGraphics

enum MediaScene:Int {case quiet, music, video}
enum Stance:Int, CaseIterable {
    case keys, crossed, headphone, bothEars, chin, belly, lifted
    var raisesNear:Bool {self != .keys}
    var raisesFar:Bool {self == .crossed || self == .bothEars || self == .belly || self == .lifted}
}
struct Arrangement {
    var pose=Stance.keys
    var progress:CGFloat=0
    var chestMix:CGFloat?
    var loweringToLaugh=false
    var accent:CGFloat=0
    var shoulder:CGFloat=0
    var angle:CGFloat=0
    var squash:CGFloat=0
    var hang:CGFloat=0
    var peak:CGFloat {
        // The two sets of elbows don't cover the same pixels. Exchange the
        // silhouettes at contact instead of superimposing transparent arms.
        if pose == .crossed || pose == .headphone || pose == .bothEars || pose == .chin || chestMix != nil {
            return progress >= 0.91 ? 1:0
        }
        return pose == .lifted || pose == .keys ? 0:ease((progress-0.888)/0.038)
    }
    // Space for a hanging computer and a damped landing, around the centre
    // of the stack. A negative projection would move the desk, not the cursor.
    func transform()->CGAffineTransform {
        let tilt=clamp(angle,-0.055,0.055)
        let room=1-0.035*hang-0.60*abs(tilt)
        let sx=room*(1+0.035*squash),sy=room*(1-0.057*squash)
        return CGAffineTransform(translationX:stage.midX,y:stage.midY+10*hang+19*squash)
            .rotated(by:tilt).scaledBy(x:sx,y:sy).translatedBy(x:-stage.midX,y:-stage.midY)
    }
}
enum Beat:Int,CaseIterable {
    case agree, grin, laugh, doubt, surprise, think, hum, adjust, tapPad, glance, yawn, nap, stretch
    case pat, tickle, guardBelly, lookLamp, turnEar, dizzy, wrist, stare, hurry, delete, powerLow, powerCritical, charging, pluggedFull, mute, louder, wake, brush, dragged
    var title:String {
        switch self {
        case .agree:return "点头认可"
        case .grin:return "眯眼忍笑"
        case .laugh:return "捧腹大笑"
        case .doubt:return "侧眼嫌弃"
        case .surprise:return "突然瞪眼"
        case .think:return "托腮思考"
        case .hum:return "扶耳哼歌"
        case .adjust:return "整理耳机"
        case .tapPad:return "轻敲掌托"
        case .glance:return "突然回头"
        case .yawn:return "打哈欠"
        case .nap:return "困得打盹"
        case .stretch:return "伸懒腰"
        case .pat:return "摸摸头"
        case .tickle:return "戳肚子"
        case .guardBelly:return "捂肚子"
        case .lookLamp:return "看苹果标志"
        case .turnEar:return "掀开耳罩"
        case .dizzy:return "晃晕了"
        case .wrist:return "甩手叹气"
        case .stare:return "无语回望"
        case .hurry:return "疯狂敲键"
        case .delete:return "又要删吗"
        case .powerLow:return "电量不足"
        case .powerCritical:return "快没电了"
        case .charging:return "接入电源"
        case .pluggedFull:return "电量充满"
        case .mute:return "静音"
        case .louder:return "音量太大"
        case .wake:return "刚刚睡醒"
        case .brush:return "追视换片"
        case .dragged:return "被拎起来"
        }
    }
    var duration:Double {
        switch self {
        case .hum:return 4.6
        case .glance,.grin,.stare,.guardBelly,.powerLow,.adjust,.charging,.mute,.dizzy,.tapPad,.turnEar,.dragged:return 2.05
        case .laugh,.stretch,.pluggedFull,.wake,.powerCritical,.yawn,.think:return 3.05
        case .hurry:return 2.18
        case .nap:return 12.5
        case .brush:return 0.54
        case .tickle,.delete,.surprise:return 1.2
        default:return 1.65
        }
    }
}
struct Cue {
    let beat:Beat
    let started:Double
    var ageEnd:Double {started+beat.duration}
    func phase(_ t:Double)->CGFloat {clamp((t-started)/beat.duration)}
    func weight(_ t:Double)->CGFloat {
        let edge=min(0.34,beat.duration*0.25)
        return ease((t-started)/edge)*ease((ageEnd-t)/(edge*1.22))
    }
}
enum PreviewAction:Int, CaseIterable {
    case music,watch,approve,giggle,laugh,doubt,surprise,holdChin,sing,drum,drag,spin,sleep,hands,head,belly,headset,light,stretch,earmuffs,wake,glance,stare,yawn
    var beat:Beat? {
        switch self {
        case .music,.watch:return nil
        case .approve:return .agree
        case .giggle:return .grin
        case .laugh:return .laugh
        case .doubt:return .doubt
        case .surprise:return .surprise
        case .holdChin:return .think
        case .glance:return .glance
        case .stare:return .stare
        case .yawn:return .yawn
        case .sing:return .hum
        case .drum:return .hurry
        case .drag:return .dragged
        case .spin:return .dizzy
        case .sleep:return .nap
        case .hands:return .wrist
        case .head:return .pat
        case .belly:return .guardBelly
        case .headset:return .turnEar
        case .light:return .lookLamp
        case .stretch:return .stretch
        case .earmuffs:return .louder
        case .wake:return .wake
        }
    }
    var scene:MediaScene {
        switch self {
        case .music:return .music
        case .watch,.approve,.giggle,.doubt,.laugh,.surprise:return .video
        default:return .quiet
        }
    }
    var title:String {beat?.title ?? (self == .music ? "听歌点头":"抱臂陪看")}
}
struct PreviewRun {
    var action:PreviewAction
    var start:Double
    var next=0
    var end:Double {start+(action.beat.map{$0.duration+1.25} ?? 6)}
    var cue:Cue? {action.beat.map{Cue(beat:$0,started:start+(action.scene == .video ? 0.9:0.18))}}
}

struct ActionState {
    var laugh:LaughSample?=nil
    var far=Reach(side:.far)
    var near=Reach(side:.near)
    var face=Expression()
    var acting=Arrangement()
    var fold=Fold()
    var light:CGFloat=0
    var still=false
    var moving=false
}

import AppKit
import QuartzCore

extension Desktop {
    var mediaLabel:String {
        if blocked || !pilot.mode.observes {return "已暂停"}
        if lidResting {return "休息中"}
        switch mediaChoice {
        case .off:return "已关闭"
        case .music:return "一直听歌"
        case .video:return "一直陪看"
        case .automatic:
            switch pilot.director.scene {
            case .quiet:return "自动"
            case .music:return "自动听歌"
            case .video:return "自动陪看"
            }
        }
    }
    func updateMedia() {
        media.stop()
        guard !blocked && observing && pilot.mode.observes else{return}
        let now=CACurrentMediaTime()
        pilot.director.setScene(mediaChoice.forced ?? .quiet,now)
        guard mediaChoice == .automatic && !test else{return}
        media.start { [weak self] scene in
            guard let self=self,!self.blocked,self.observing,self.pilot.mode.observes,self.mediaChoice == .automatic else{return}
            if self.pilot.director.scene != scene {
                self.pilot.director.setScene(scene,CACurrentMediaTime())
                self.setTooltip();self.wantFrame()
            }
        }
    }
    @objc func selectMedia(_ item:NSMenuItem) {
        guard let requested=MediaChoice(rawValue:item.tag) else{return}
        guard requested != mediaChoice else{return}
        mediaChoice=requested;remember(requested.rawValue,"mediaChoice")
        updateMedia()
        setTooltip()
        if observing {wantFrame()}
    }
    @objc func preferMusic() {
        guard !test && mediaChoice == .automatic else{return}
        if media.useMusicState {
            media.useMusicState=false;remember(false,"readMusic")
            updateMedia();setTooltip();return
        }
        guard observing && !blocked else{return}
        let info=NSAlert()
        if MediaMonitor.musicPID==nil {
            info.messageText="请先打开“音乐”"
            info.informativeText="普通自动判断已经可用。精确读取只在 Apple Music 打开时可选。"
            info.runModal();return
        }
        info.messageText="读取 Apple Music 的播放状态？"
        info.informativeText="开启后向“音乐”询问是否正在播放。不会读取歌曲名、改变播放或录音。macOS 可能会请求自动化权限。"
        info.addButton(withTitle:"继续");info.addButton(withTitle:"取消")
        guard info.runModal() == .alertFirstButtonReturn else{return}
        media.requestState { [weak self] ok in
            guard let self=self else{return}
            self.remember(ok,"readMusic")
            if !ok {
                let note=NSAlert()
                note.messageText="仍在使用普通自动判断"
                note.informativeText="未取得播放状态，仍可使用音频输出状态或手动选择。"
                if !self.blocked {note.runModal()}
            }
            if self.mediaChoice == .automatic {self.updateMedia();self.setTooltip()}
        }
    }
}

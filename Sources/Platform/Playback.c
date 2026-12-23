#include "Hinge.h"
#include <CoreAudio/CoreAudio.h>
#include <libproc.h>
#include <unistd.h>
#include <string.h>
// A macOS 14 fallback. Only query the active output flag for playback
// processes; don't install a tap or touch microphone/audio data.
int mediaOutputs(uint32_t *pids,int limit) {
    AudioObjectPropertyAddress list={kAudioHardwarePropertyProcessObjectList,kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    AudioObjectID objects[512];
    UInt32 bytes=sizeof(objects);
    if (!AudioObjectHasProperty(kAudioObjectSystemObject,&list) ||
        AudioObjectGetPropertyData(kAudioObjectSystemObject,&list,0,NULL,&bytes,objects))return 0;
    int found=0;
    AudioObjectPropertyAddress running={kAudioProcessPropertyIsRunningOutput,kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    AudioObjectPropertyAddress property={kAudioProcessPropertyPID,kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    for(int i=0;i<bytes/sizeof(AudioObjectID) && found<limit;i++){
        UInt32 active=0,count=sizeof(active);
        if(AudioObjectGetPropertyData(objects[i],&running,0,NULL,&count,&active) || !active)continue;
        pid_t pid=0;count=sizeof(pid);
        if(!AudioObjectGetPropertyData(objects[i],&property,0,NULL,&count,&pid) && pid>0)pids[found++]=(uint32_t)pid;
    }
    return found;
}
int isAudioFilePlayer(int32_t pid) {
    char name[256]={0};
    return proc_name(pid,name,sizeof(name))>0 && !strcmp(name,"afplay");
}

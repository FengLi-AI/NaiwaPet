#include "Hinge.h"
#include <CoreFoundation/CoreFoundation.h>
#include <CoreAudio/CoreAudio.h>
#include <AudioToolbox/AudioHardwareService.h>
#include <IOKit/ps/IOPowerSources.h>
#include <IOKit/ps/IOPSKeys.h>
#include <math.h>

// Only public, read-only properties of the internal battery and default output.
// Unknown fields stay at -1. A missing device never fabricates a transition.
static int equals(CFDictionaryRef desc,CFStringRef key,CFTypeRef value) {
    CFTypeRef object=CFDictionaryGetValue(desc,key);
    return object && CFEqual(object,value);
}
static int integer(CFDictionaryRef desc,CFStringRef key) {
    CFNumberRef n=(CFNumberRef)CFDictionaryGetValue(desc,key);
    int value;
    if (n && CFGetTypeID(n)==CFNumberGetTypeID() && CFNumberGetValue(n,kCFNumberIntType,&value))return value;
    return -1;
}

BatteryReading petBattery(void) {
    BatteryReading out={-1,-1,-1};
    CFTypeRef info=IOPSCopyPowerSourcesInfo();
    if (!info)return out;
    CFArrayRef devices=IOPSCopyPowerSourcesList(info);
    if (devices) {
        for (CFIndex i=0;i<CFArrayGetCount(devices);i++) {
            CFDictionaryRef d=IOPSGetPowerSourceDescription(info,CFArrayGetValueAtIndex(devices,i));
            if (!d || !equals(d,CFSTR(kIOPSTypeKey),CFSTR(kIOPSInternalBatteryType)) ||
               equals(d,CFSTR(kIOPSIsPresentKey),kCFBooleanFalse))continue;
            int capacity=integer(d,CFSTR(kIOPSCurrentCapacityKey));
            int maximum=integer(d,CFSTR(kIOPSMaxCapacityKey));
            if (capacity>=0 && maximum>0 && capacity<=maximum) {
                out.percent=(int)lround(100.0*(double)capacity/(double)maximum);
                if (equals(d,CFSTR(kIOPSPowerSourceStateKey),CFSTR(kIOPSACPowerValue)))out.external=1;
                else if (equals(d,CFSTR(kIOPSPowerSourceStateKey),CFSTR(kIOPSBatteryPowerValue)))out.external=0;
                out.charged=capacity==maximum || equals(d,CFSTR(kIOPSIsChargedKey),kCFBooleanTrue);
                break;
            }
        }
        CFRelease(devices);
    }
    CFRelease(info);
    return out;
}
static int readFlag(AudioDeviceID id,AudioObjectPropertySelector what,AudioObjectPropertyElement element,void *value) {
    AudioObjectPropertyAddress prop={what,kAudioDevicePropertyScopeOutput,element};
    UInt32 size=4;
    return AudioObjectHasProperty(id,&prop) && !AudioObjectGetPropertyData(id,&prop,0,NULL,&size,value) && size==4;
}
VolumeReading petVolume(void) {
    VolumeReading out={0,-1,-1};
    AudioObjectPropertyAddress prop={kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    AudioDeviceID id=kAudioObjectUnknown;
    UInt32 size=sizeof(id);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject,&prop,0,NULL,&size,&id) || !id)return out;
    out.device=id;
    UInt32 flag;
    if (readFlag(id,kAudioDevicePropertyMute,0,&flag))out.muted=!!flag;
    Float32 v;
    if (!readFlag(id,kAudioHardwareServiceDeviceProperty_VirtualMainVolume,0,&v) &&
        !readFlag(id,kAudioDevicePropertyVolumeScalar,0,&v)){
        Float32 a,b;
        if (!readFlag(id,kAudioDevicePropertyVolumeScalar,1,&a))return out;
        if (!readFlag(id,kAudioDevicePropertyVolumeScalar,2,&b))b=a;
        v=(a+b)/2;
    }
    if (isfinite(v) && v>=0 && v<=1)out.volume=v;
    return out;
}

#include <mach/mach.h>
uint64_t petMemoryBytes(void) {
    task_vm_info_data_t vm={0};
    mach_msg_type_number_t n=TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(),TASK_VM_INFO,(task_info_t)&vm,&n)!=KERN_SUCCESS) return 0;
    return vm.phys_footprint;
}

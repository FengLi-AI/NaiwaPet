#include <IOKit/hid/IOHIDManager.h>
#include "Hinge.h"
// Only the dedicated Apple hinge sensor, never a keyboard or pointer.
static IOHIDDeviceRef hinge;
void closeHinge(void) {
    if (hinge) {
        IOHIDDeviceClose(hinge,kIOHIDOptionsTypeNone);
        CFRelease(hinge);
        hinge=NULL;
    }
}
static void resolveHinge(void) {
    IOHIDManagerRef m=IOHIDManagerCreate(kCFAllocatorDefault,0);
    if (!m) return;
    const void *names[]={CFSTR(kIOHIDVendorIDKey),CFSTR(kIOHIDDeviceUsagePageKey),CFSTR(kIOHIDDeviceUsageKey)};
    int values[]={0x05ac,0x20,0x8a};
    const void *spec[3];
    for(int n=0;n<3;n++)spec[n]=CFNumberCreate(NULL,kCFNumberIntType,&values[n]);
    CFDictionaryRef dict=CFDictionaryCreate(NULL,names,spec,3,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
    IOHIDManagerSetDeviceMatching(m,dict);
    for(int n=0;n<3;n++) CFRelease(spec[n]);
    CFRelease(dict);
    CFSetRef devices=IOHIDManagerCopyDevices(m);
    if(devices) {
        CFIndex count=CFSetGetCount(devices);
        if(count>0 && count<20) {
            const void *all[20];
            CFSetGetValues(devices,all);
            for(int i=0;i<count;i++){
                IOHIDDeviceRef device=(IOHIDDeviceRef)all[i];
                if (!IOHIDDeviceConformsTo(device,0x20,0x8a))continue;
                if(IOHIDDeviceOpen(device,0)==kIOReturnSuccess) {
                    hinge=(IOHIDDeviceRef)CFRetain(device);
                    break;
                }
            }
        }
        CFRelease(devices);
    }
    CFRelease(m);
}
int currentHinge(void) {
    if (!hinge)resolveHinge();
    if (!hinge)return -1;
    uint8_t bytes[16]={0};
    CFIndex n=sizeof(bytes);
    IOReturn rc=IOHIDDeviceGetReport(hinge,kIOHIDReportTypeFeature,1,bytes,&n);
    if(rc!=kIOReturnSuccess || n<3 || bytes[0]!=1){closeHinge();return -1;}
    unsigned degrees=(unsigned)bytes[1]+256u*bytes[2];
    return degrees<=180?(int)degrees:-1;
}
#ifdef TEST_HINGE
#include <stdio.h>
int main(void){
    int a=currentHinge();
    closeHinge();
    printf("lid=%d\n",a);
    return a<0?1:0;
}
#endif

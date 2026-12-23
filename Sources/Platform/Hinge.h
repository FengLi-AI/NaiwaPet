#pragma once
int currentHinge(void);
void closeHinge(void);


#include <stdint.h>
int mediaOutputs(uint32_t *pids,int limit);
int isAudioFilePlayer(int32_t pid);

typedef struct { int percent, external, charged; } BatteryReading;
typedef struct { uint32_t device; float volume; int muted; } VolumeReading;

BatteryReading petBattery(void);
VolumeReading petVolume(void);

uint64_t petMemoryBytes(void);

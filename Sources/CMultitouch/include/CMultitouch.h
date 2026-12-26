#ifndef CMULTITOUCH_H
#define CMULTITOUCH_H

#include <CoreFoundation/CoreFoundation.h>
#include <stdbool.h>
#include <stdint.h>

// MultitouchSupport.framework is private and undocumented. The layout below is
// the widely used community description of it; every symbol is resolved with
// dlsym so a macOS release that drops one disables touch instead of crashing.

typedef struct { float x, y; } FSKVector;
typedef struct { FSKVector position, velocity; } FSKReadout;

typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    int32_t state;        // 3 = just touched, 4 = touching, others = hovering/leaving
    int32_t fingerID;
    int32_t handID;
    FSKReadout normalized; // 0...1, origin bottom-left
    float size;
    int32_t reserved1;
    float angle, majorAxis, minorAxis;
    FSKReadout absolute;
    int32_t reserved2, reserved3;
    float density;
} FSKTouch;

typedef void *FSKDeviceRef;
typedef int (*FSKFrameCallback)(FSKDeviceRef device, FSKTouch *touches, int32_t count,
                                double timestamp, int32_t frame);

bool FSKMultitouchAvailable(void);
/// Returns a retained array of devices, or NULL.
CFArrayRef FSKCopyDevices(void) CF_RETURNS_RETAINED;
int FSKDeviceFamily(FSKDeviceRef device);
bool FSKDeviceIsBuiltIn(FSKDeviceRef device);
/// Surface size in hundredths of a millimetre.
void FSKDeviceSurface(FSKDeviceRef device, int32_t *width, int32_t *height);
void FSKDeviceStart(FSKDeviceRef device, FSKFrameCallback callback);
void FSKDeviceStop(FSKDeviceRef device, FSKFrameCallback callback);

/// Mission Control family. `name` is a Dock notification such as "com.apple.expose.awake".
bool FSKDockNotify(CFStringRef name);
/// Built-in display brightness, 0...1. Return false when unsupported.
bool FSKGetBrightness(uint32_t display, float *value);
bool FSKSetBrightness(uint32_t display, float value);

#endif

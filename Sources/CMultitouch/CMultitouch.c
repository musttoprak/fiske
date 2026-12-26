#include "CMultitouch.h"
#include <dlfcn.h>
#include <pthread.h>

_Static_assert(sizeof(FSKTouch) == 96, "touch layout must match the framework");

static CFArrayRef (*pCreateList)(void);
static void (*pRegister)(FSKDeviceRef, FSKFrameCallback);
static void (*pUnregister)(FSKDeviceRef, FSKFrameCallback);
static int (*pStart)(FSKDeviceRef, int);
static int (*pStop)(FSKDeviceRef);
static int (*pFamily)(FSKDeviceRef, int *);
static bool (*pBuiltIn)(FSKDeviceRef);
static int (*pSurface)(FSKDeviceRef, int32_t *, int32_t *);
static int (*pDock)(CFStringRef, int);
static int (*pGetBrightness)(uint32_t, float *);
static int (*pSetBrightness)(uint32_t, float);

static void load(void) {
    void *mt = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY);
    if (mt) {
        pCreateList = dlsym(mt, "MTDeviceCreateList");
        pRegister = dlsym(mt, "MTRegisterContactFrameCallback");
        pUnregister = dlsym(mt, "MTUnregisterContactFrameCallback");
        pStart = dlsym(mt, "MTDeviceStart");
        pStop = dlsym(mt, "MTDeviceStop");
        pFamily = dlsym(mt, "MTDeviceGetFamilyID");
        pBuiltIn = dlsym(mt, "MTDeviceIsBuiltIn");
        pSurface = dlsym(mt, "MTDeviceGetSensorSurfaceDimensions");
    }
    void *as = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY);
    if (as) pDock = dlsym(as, "CoreDockSendNotification");
    void *ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY);
    if (ds) {
        pGetBrightness = dlsym(ds, "DisplayServicesGetBrightness");
        pSetBrightness = dlsym(ds, "DisplayServicesSetBrightness");
    }
}

static void ensure(void) {
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    pthread_once(&once, load);
}

bool FSKMultitouchAvailable(void) {
    ensure();
    return pCreateList && pRegister && pUnregister && pStart && pStop && pFamily;
}

CFArrayRef FSKCopyDevices(void) { return FSKMultitouchAvailable() ? pCreateList() : NULL; }

int FSKDeviceFamily(FSKDeviceRef d) {
    int family = 0;
    if (FSKMultitouchAvailable()) pFamily(d, &family);
    return family;
}

bool FSKDeviceIsBuiltIn(FSKDeviceRef d) { ensure(); return pBuiltIn && pBuiltIn(d); }

void FSKDeviceSurface(FSKDeviceRef d, int32_t *w, int32_t *h) {
    ensure();
    *w = 0; *h = 0;
    if (pSurface) pSurface(d, w, h);
}

void FSKDeviceStart(FSKDeviceRef d, FSKFrameCallback cb) {
    if (!FSKMultitouchAvailable()) return;
    pRegister(d, cb);
    pStart(d, 0);
}

void FSKDeviceStop(FSKDeviceRef d, FSKFrameCallback cb) {
    if (!FSKMultitouchAvailable()) return;
    pUnregister(d, cb);
    pStop(d);
}

bool FSKDockNotify(CFStringRef name) {
    ensure();
    if (!pDock) return false;
    pDock(name, 0);
    return true;
}

bool FSKGetBrightness(uint32_t display, float *value) {
    ensure();
    return pGetBrightness && pGetBrightness(display, value) == 0;
}

bool FSKSetBrightness(uint32_t display, float value) {
    ensure();
    return pSetBrightness && pSetBrightness(display, value) == 0;
}

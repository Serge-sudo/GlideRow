#import "TouchBridge.h"
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <math.h>
#include <stdatomic.h>
#include <time.h>

// MultitouchSupport's contact layout is private. Depend only on the phase,
// normalized position and record stride, validating values before use.
typedef struct {
    uint8_t prefix[20];
    int32_t phase;
    uint8_t identity[8];
    float x, y;
    uint8_t remainder[56];
} Contact;

_Static_assert(sizeof(Contact) == 96 && offsetof(Contact, x) == 32, "Unexpected contact ABI");
typedef struct { int count; double x, y, time; } Sample;
typedef int32_t (*Listener)(CFTypeRef, const Contact *, int32_t, double, int32_t);

static struct {
    CFArrayRef (*list)(void);
    bool (*builtIn)(CFTypeRef);
    void (*attach)(CFTypeRef, Listener);
    void (*detach)(CFTypeRef, Listener);
    int32_t (*start)(CFTypeRef, int);
    int32_t (*stop)(CFTypeRef);
    bool (*running)(CFTypeRef);
} mt;
static CFArrayRef devices;
static CFTypeRef device;
static EdgeFrame receiver;
static atomic_uint generation;
static atomic_int inFlight;

static bool loadAPI(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
                           RTLD_LAZY | RTLD_LOCAL);
        if (!lib) return;
        mt.list = dlsym(lib, "MTDeviceCreateList");
        mt.builtIn = dlsym(lib, "MTDeviceIsBuiltIn");
        mt.attach = dlsym(lib, "MTRegisterContactFrameCallback");
        mt.detach = dlsym(lib, "MTUnregisterContactFrameCallback");
        mt.start = dlsym(lib, "MTDeviceStart");
        mt.stop = dlsym(lib, "MTDeviceStop");
        mt.running = dlsym(lib, "MTDeviceIsRunning");
    });
    return mt.list && mt.builtIn && mt.attach && mt.detach && mt.start && mt.stop && mt.running;
}

static double uptime(void) {
    return clock_gettime_nsec_np(CLOCK_UPTIME_RAW) * 1e-9;
}

static Sample decode(const Contact *contacts, int32_t n, double time) {
    Sample sample = {0, 0, 0, time};
    // A count above two cancels the stroke without triggering a button.
    const Sample cancel = {3, 0, 0, time};
    if (n < 0 || n > 12 || (n && !contacts)) return cancel;
    for (int i = 0; i < n; ++i) {
        const Contact *p = &contacts[i];
        if (p->phase < 0 || p->phase > 7) return cancel;
        if (p->phase != 3 && p->phase != 4) continue; // contact began or is touching
        if (++sample.count > 2) return cancel;
        if (!isfinite(p->x) || !isfinite(p->y) || p->x < -0.03 || p->x > 1.03 ||
            p->y < -0.03 || p->y > 1.03) return cancel;
        sample.x += fmin(1, fmax(0, p->x));
        sample.y += fmin(1, fmax(0, p->y));
    }
    if (sample.count == 2) { sample.x /= 2; sample.y /= 2; }
    return sample;
}

// The driver owns the input buffer. Only scalar values cross threads.
// Zero always returns control to the system gesture recognizer.
static int32_t frame(CFTypeRef source, const Contact *contacts, int32_t n, double timestamp, int32_t number) {
    unsigned epoch = atomic_load(&generation);
    if (!(epoch & 1) || atomic_load(&inFlight) >= 16) return 0;
    Sample sample = decode(contacts, n, uptime());
    atomic_fetch_add(&inFlight, 1);
    dispatch_async(dispatch_get_main_queue(), ^{
        atomic_fetch_sub(&inFlight, 1);
        if (epoch != atomic_load(&generation) || !receiver) return;
        if (uptime() - sample.time > 0.12) {
            receiver(3, 0, 0, sample.time);
        } else {
            receiver(sample.count, sample.x, sample.y, sample.time);
        }
    });
    return 0;
}

static CFTypeRef builtInPad(CFArrayRef list) {
    if (!list) return NULL;
    for (CFIndex i = 0; i < CFArrayGetCount(list); ++i) {
        CFTypeRef candidate = CFArrayGetValueAtIndex(list, i);
        if (mt.builtIn(candidate)) return candidate;
    }
    return NULL;
}

bool EdgeStart(EdgeFrame callback) {
    if (!callback || device || !loadAPI()) return false;
    devices = mt.list();
    device = builtInPad(devices);
    if (!device) {
        if (devices) CFRelease(devices);
        devices = NULL;
        return false;
    }
    receiver = callback;
    atomic_fetch_add(&generation, 1);
    mt.attach(device, frame);
    mt.start(device, 0);
    if (mt.running(device)) return true;
    EdgeStop();
    return false;
}

void EdgeStop(void) {
    if (!device) return;
    atomic_fetch_add(&generation, 1);
    receiver = NULL;
    mt.detach(device, frame);
    mt.stop(device);
    device = NULL;
    CFRelease(devices);
    devices = NULL;
}

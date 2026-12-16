#include <IOKit/hid/IOHIDManager.h>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

CFIndex brawlhat_translate(CFIndex raw, uint32_t type);
CFIndex (*brawlhat_air_reader(void))(IOHIDValueRef);
CFIndex (*brawlhat_call)(IOHIDValueRef) = NULL;

typedef double (*hat_fn)(void *ctrl, double value, int logical_max);

static const int k_types[4] = {0xB, 0xC, 0xD, 0xE};
/* Game action bits produced by each AIR type under the stock map. */
static const int k_game_bit[4] = {2, 8, 4, 1}; /* Down, Right, Left, Up */
static const uint8_t k_want[9] = {0, 1, 1 | 8, 8, 8 | 2, 2, 2 | 4, 4, 4 | 1};
static const char *k_name[9] = {"rest", "N", "NE", "E", "SE", "S", "SW", "W", "NW"};

static hat_fn load_air(void) {
    const char *path = "/Users/enzoenrico/Library/Application Support/Steam/steamapps/common/Brawlhalla/Brawlhalla.app/Contents/Frameworks/Adobe AIR.framework/Versions/1.0/Adobe AIR";
    if (!dlopen(path, RTLD_NOW)) {
        printf("dlopen AIR: %s\n", dlerror());
        return NULL;
    }
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        const char *name = _dyld_get_image_name(i);
        if (name && strstr(name, "Adobe AIR")) {
            return (hat_fn)(_dyld_get_image_vmaddr_slide(i) + 0x7c8846);
        }
    }
    return NULL;
}

static int air_pressed(hat_fn hat, unsigned char *ctrl, int type, CFIndex value) {
    memset(ctrl, 0, 0x100);
    *(uint32_t *)(ctrl + 0xD0) = (uint32_t)type;
    return hat(ctrl, (double)value, 8) > 0.5;
}

/* Call the interposed reader with r15 aimed at a fake AIR control. */
extern CFIndex read_with_type(IOHIDValueRef value, void *ctrl);

int main(void) {
    int fail = 0;
    hat_fn hat = load_air();
    if (!hat) return 1;
    brawlhat_call = brawlhat_air_reader();
    if (!brawlhat_call) {
        printf("AIR reader missing\n");
        return 1;
    }
    unsigned char ctrl[0x100];

    printf("decoder vs stock map\n");
    for (int raw = 0; raw <= 8; raw++) {
        int got = 0;
        for (int i = 0; i < 4; i++) {
            CFIndex fed = brawlhat_translate(raw, (uint32_t)k_types[i]);
            if (air_pressed(hat, ctrl, k_types[i], fed)) got |= k_game_bit[i];
        }
        int ok = got == k_want[raw];
        printf("  %s raw %d -> game bits %d expect %d %s\n", k_name[raw], raw, got, k_want[raw], ok ? "ok" : "FAIL");
        if (!ok) fail++;
    }

    IOHIDManagerRef mgr = IOHIDManagerCreate(kCFAllocatorDefault, kIOHIDOptionsTypeNone);
    int vid = 0x045E, pid = 0x0B13;
    CFMutableDictionaryRef match = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFNumberRef v = CFNumberCreate(NULL, kCFNumberIntType, &vid);
    CFNumberRef p = CFNumberCreate(NULL, kCFNumberIntType, &pid);
    CFDictionarySetValue(match, CFSTR(kIOHIDVendorIDKey), v);
    CFDictionarySetValue(match, CFSTR(kIOHIDProductIDKey), p);
    IOHIDManagerSetDeviceMatching(mgr, match);
    IOHIDManagerOpen(mgr, kIOHIDOptionsTypeNone);
    CFSetRef set = IOHIDManagerCopyDevices(mgr);
    IOHIDValueRef hat_value = NULL;
    if (set && CFSetGetCount(set) > 0) {
        IOHIDDeviceRef dev;
        CFSetGetValues(set, (const void **)&dev);
        CFArrayRef elems = IOHIDDeviceCopyMatchingElements(dev, NULL, 0);
        CFIndex n = elems ? CFArrayGetCount(elems) : 0;
        for (CFIndex i = 0; i < n; i++) {
            IOHIDElementRef e = (IOHIDElementRef)CFArrayGetValueAtIndex(elems, i);
            if (IOHIDElementGetUsagePage(e) == kHIDPage_GenericDesktop &&
                IOHIDElementGetUsage(e) == kHIDUsage_GD_Hatswitch &&
                IOHIDElementGetLogicalMax(e) == 8) {
                IOHIDDeviceGetValue(dev, e, &hat_value);
                if (hat_value) CFRetain(hat_value);
                break;
            }
        }
        if (elems) CFRelease(elems);
    }
    if (!hat_value) {
        printf("live hat missing\n");
        fail++;
    } else {
        CFIndex seen = brawlhat_call(hat_value);
        printf("live rest through AIR stub = %ld\n", (long)seen);
        if (seen != 8) fail++;
        unsigned char live_ctrl[0x100];
        memset(live_ctrl, 0, sizeof live_ctrl);
        int bits = 0;
        for (int i = 0; i < 4; i++) {
            *(uint32_t *)(live_ctrl + 0xD0) = (uint32_t)k_types[i];
            CFIndex fed = read_with_type(hat_value, live_ctrl);
            if (air_pressed(hat, ctrl, k_types[i], fed)) bits |= k_game_bit[i];
            printf("  live type %d fed %ld\n", k_types[i], (long)fed);
        }
        printf("live rest game bits %d %s\n", bits, bits == 0 ? "ok" : "FAIL");
        if (bits != 0) fail++;
        CFRelease(hat_value);
    }
    printf(fail ? "FAILED %d\n" : "ALL PASS\n", fail);
    return fail ? 1 : 0;
}

/* Rewrites the Xbox Bluetooth hat before Adobe AIR reads it.
   Brawlhalla's Mac map binds the hat's Up control to Down, and AIR
   treats the resting null value 0 as Up. This leaves the game files
   alone and feeds AIR values that match that stock map. */

#include <IOKit/hid/IOHIDElement.h>
#include <IOKit/hid/IOHIDUsageTables.h>
#include <IOKit/hid/IOHIDValue.h>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

/* Game actions for device hat 0..8: null, N, NE, E, SE, S, SW, W, NW.
   bit 0 Up, bit 1 Down, bit 2 Left, bit 3 Right. */
static const uint8_t k_want[9] = {
    0, 1, 1 | 8, 8, 8 | 2, 2, 2 | 4, 4, 4 | 1
};

/* Stock Init.swz binds BUTTON_4..7, which AIR numbers by hat type:
   0xB Up-type    -> game Down, pressed only by hat value 0
   0xC Down-type  -> game Right, pressed only by hat value 4
   0xD Left-type  -> game Left, pressed only by hat value 6
   0xE Right-type -> game Up, pressed only by hat value 2
   Hat value 8 is in range of logical max 8 but fails every direction test. */
static int action_bit(uint32_t type) {
    switch (type) {
    case 0xB: return 2;
    case 0xC: return 8;
    case 0xD: return 4;
    case 0xE: return 1;
    default: return 0;
    }
}

static CFIndex pure_press(uint32_t type) {
    switch (type) {
    case 0xB: return 0;
    case 0xC: return 4;
    case 0xD: return 6;
    case 0xE: return 2;
    default: return 8;
    }
}

static CFIndex fallback_value(CFIndex raw) {
    switch (raw) {
    case 0: return 8;
    case 1: return 2;
    case 2: return 3;
    case 3: return 4;
    case 5: return 0;
    case 6: return 7;
    case 7: return 6;
    case 4:
    case 8: return 8;
    default: return raw;
    }
}

CFIndex brawlhat_translate(CFIndex raw, uint32_t type) {
    if (raw < 0 || raw > 8) return raw;
    int bit = action_bit(type);
    if (!bit) return fallback_value(raw);
    if (k_want[raw] & bit) return pure_press(type);
    return 8;
}

static uint32_t type_from_r15(uintptr_t r15) {
    if (r15 < 0x10000) return 0;
    uint32_t type = 0;
    vm_size_t got = 0;
    kern_return_t kr = vm_read_overwrite(mach_task_self(),
        (vm_address_t)(r15 + 0xD0), sizeof type,
        (vm_address_t)&type, &got);
    if (kr != KERN_SUCCESS || got != sizeof type) return 0;
    if (type < 0xB || type > 0xE) return 0;
    return type;
}

static CFIndex (*real_get)(IOHIDValueRef) = NULL;
/* AIR x86_64 file addresses. The hat value is read through this one stub. */
static const uintptr_t k_stub_va = 0xa7a66a;
static const uintptr_t k_got_va = 0x10618d0;

static void resolve_real(void) {
    if (real_get) return;
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY | RTLD_NOLOAD);
    if (!iokit) iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    real_get = (CFIndex (*)(IOHIDValueRef))dlsym(iokit, "IOHIDValueGetIntegerValue");
}

extern CFIndex hooked_get(IOHIDValueRef value);

static void patch_air(intptr_t slide, const char *name) {
    if (!name || !strstr(name, "Adobe AIR")) return;
    resolve_real();
    void **slot = (void **)(slide + k_got_va);
    if (*slot == (void *)hooked_get) return;
    vm_protect(mach_task_self(), (vm_address_t)slot & ~0xFFFull, 0x1000,
               0, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    *slot = (void *)hooked_get;
    FILE *log = fopen("/Users/enzoenrico/.local/share/brawlhatfix.log", "a");
    if (log) {
        fprintf(log, "patched %s pid %d\n", name, getpid());
        fclose(log);
    }
}

static void on_image(const struct mach_header *header, intptr_t slide) {
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        if (_dyld_get_image_header(i) == header) {
            patch_air(slide, _dyld_get_image_name(i));
            return;
        }
    }
}

/* Called from hooked_get, which is asm so the incoming r15 is still
   the caller's. AIR keeps the control pointer in r15 across this call. */
CFIndex hatfix_from_value(IOHIDValueRef value, uintptr_t caller_r15) {
    resolve_real();
    CFIndex raw = real_get(value);
    if (!value) return raw;
    IOHIDElementRef element = IOHIDValueGetElement(value);
    if (!element) return raw;
    if (IOHIDElementGetUsagePage(element) != kHIDPage_GenericDesktop) return raw;
    if (IOHIDElementGetUsage(element) != kHIDUsage_GD_Hatswitch) return raw;
    if (IOHIDElementGetLogicalMin(element) != 1) return raw;
    if (IOHIDElementGetLogicalMax(element) != 8) return raw;
    return brawlhat_translate(raw, type_from_r15(caller_r15));
}

CFIndex (*brawlhat_air_reader(void))(IOHIDValueRef) {
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        const char *name = _dyld_get_image_name(i);
        if (name && strstr(name, "Adobe AIR")) {
            return (CFIndex (*)(IOHIDValueRef))(_dyld_get_image_vmaddr_slide(i) + k_stub_va);
        }
    }
    return NULL;
}

__attribute__((constructor)) static void hatfix_loaded(void) {
    FILE *log = fopen("/Users/enzoenrico/.local/share/brawlhatfix.log", "a");
    if (log) {
        fprintf(log, "loaded pid %d\n", getpid());
        fclose(log);
    }
    _dyld_register_func_for_add_image(on_image);
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        patch_air(_dyld_get_image_vmaddr_slide(i), _dyld_get_image_name(i));
    }
}

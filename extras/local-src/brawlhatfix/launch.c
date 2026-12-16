#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static int bundle_executable(const char *app, char *out, size_t outlen) {
    struct stat st;
    if (stat(app, &st) != 0 || !S_ISDIR(st.st_mode)) return 0;
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)app, (CFIndex)strlen(app), true);
    if (!url) return 0;
    CFBundleRef bundle = CFBundleCreate(NULL, url);
    CFRelease(url);
    if (!bundle) return 0;
    CFURLRef exe = CFBundleCopyExecutableURL(bundle);
    CFRelease(bundle);
    if (!exe) return 0;
    Boolean ok = CFURLGetFileSystemRepresentation(exe, true, (UInt8 *)out, outlen);
    CFRelease(exe);
    return ok ? 1 : 0;
}

int main(int argc, char **argv) {
    if (argc < 2) return 1;
    char resolved[4096];
    if (bundle_executable(argv[1], resolved, sizeof resolved)) argv[1] = resolved;
    const char *mine = "/Users/enzoenrico/.local/lib/libbrawlhatfix.dylib";
    const char *existing = getenv("DYLD_INSERT_LIBRARIES");
    char joined[8192];
    if (existing && existing[0] && !strstr(existing, mine))
        snprintf(joined, sizeof joined, "%s:%s", mine, existing);
    else if (!existing || !existing[0])
        snprintf(joined, sizeof joined, "%s", mine);
    else
        snprintf(joined, sizeof joined, "%s", existing);
    setenv("DYLD_INSERT_LIBRARIES", joined, 1);
    execv(argv[1], argv + 1);
    perror("execv");
    return 1;
}


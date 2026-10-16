// Small wrapper around the pinned MIT-licensed yabai loader.
// Building does not attach to Dock or execute this program.
#define main MFUpstreamLoaderMain
#include "vendor/yabai-loader.m"
#undef main
#include <limits.h>
#include <sys/stat.h>

int main(int argc,char **argv) {
    @autoreleasepool {
        if (argc!=2 || strcmp(argv[1],"--dock-probe")!=0) {
            fprintf(stderr,"Not run. This program injects the adjacent MonitorFitDockProbe.dylib into the system Dock. It requires a separately approved security-changing experiment and the explicit --dock-probe argument.\n");
            return 64;
        }
        if (geteuid()!=0) {
            fprintf(stderr,"Not run: the Dock probe requires a separately approved privileged invocation.\n");
            return 77;
        }
        NSArray<NSRunningApplication *> *apps=[NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.dock"];
        if (apps.count!=1 || ![apps[0].bundleURL.path isEqualToString:@"/System/Library/CoreServices/Dock.app"]) {
            fprintf(stderr,"Not run: expected system Dock not found.\n");
            return 69;
        }
        char executable[PATH_MAX];
        if (!realpath(argv[0],executable)) { perror("realpath"); return 66; }
        char *slash=strrchr(executable,'/');
        if (!slash) return 66;
        *slash='\0';
        static char probe[PATH_MAX];
        int length=snprintf(probe,sizeof(probe),"%s/MonitorFitDockProbe.dylib",executable);
        // Upstream reserves 104 bytes for this path in its injection stub.
        if (length<1 || length>=104) {
            fprintf(stderr,"Not run: payload path exceeds upstream loader's 103-byte limit.\n");
            return 65;
        }
        struct stat info;
        if (lstat(probe,&info)!=0 || !S_ISREG(info.st_mode) || (info.st_mode & (S_IWGRP|S_IWOTH))) {
            fprintf(stderr,"Not run: expected payload is missing or has unsafe file permissions.\n");
            return 66;
        }
        payload_path=probe;
        return MFUpstreamLoaderMain(argc,argv);
    }
}

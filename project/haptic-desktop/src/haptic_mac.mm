#include "haptic_desktop.hpp"
#import <AppKit/AppKit.h>
#include <atomic>
static std::atomic<unsigned> generation{0};

void desktopHapticInitialize() {}
void desktopHapticDispose() { desktopHapticStop(); }
bool desktopHapticSupported()
{
    if (@available(macOS 10.11, *)) return NSHapticFeedbackManager.defaultPerformer != nil;
    return false;
}
void desktopHapticStop() { ++generation; }
void desktopHapticVibrate(double duration, double amplitude, double sharpness)
{
    if (duration <= 0 || amplitude <= 0) return;
    const unsigned token = generation.load();
    dispatch_async(dispatch_get_main_queue(), ^{
        if (token != generation.load()) return;
        if (@available(macOS 10.11, *)) {
            const NSHapticFeedbackPattern pattern = sharpness >= 0.75
                ? NSHapticFeedbackPatternAlignment
                : (sharpness <= 0.25 ? NSHapticFeedbackPatternLevelChange : NSHapticFeedbackPatternGeneric);
            [NSHapticFeedbackManager.defaultPerformer performFeedbackPattern:pattern
                performanceTime:NSHapticFeedbackPerformanceTimeNow];
        }
    });
}

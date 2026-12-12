#include "haptic_desktop.hpp"
#include <linux/input.h>
#include <sys/ioctl.h>
#include <fcntl.h>
#include <unistd.h>
#include <dirent.h>
#include <cerrno>
#include <cstring>
#include <string>
#include <vector>
#include <chrono>
#include <algorithm>

struct HapticDevice {
    int fd;
    int effect;
    bool rumble;
    std::string path;
};
static std::vector<HapticDevice> devices;
static std::chrono::steady_clock::time_point nextScan;

static bool bitSet(const unsigned long *bits, unsigned bit)
{
    return (bits[bit / (8 * sizeof(unsigned long))] & (1UL << (bit % (8 * sizeof(unsigned long))))) != 0;
}

void desktopHapticInitialize()
{
    const auto now = std::chrono::steady_clock::now();
    if (now < nextScan) return;
    nextScan = now + std::chrono::seconds(2);
    DIR *directory = opendir("/dev/input");
    if (!directory) return;
    while (dirent *entry = readdir(directory)) {
        if (std::strncmp(entry->d_name, "event", 5) != 0) continue;
        const std::string path = std::string("/dev/input/") + entry->d_name;
        const int fd = open(path.c_str(), O_RDWR | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) continue;
        unsigned long keys[(KEY_CNT + 8 * sizeof(unsigned long) - 1) / (8 * sizeof(unsigned long))]{};
        unsigned long effects[(FF_CNT + 8 * sizeof(unsigned long) - 1) / (8 * sizeof(unsigned long))]{};
        const bool duplicate = std::any_of(devices.begin(), devices.end(),
            [&](const HapticDevice &device) { return device.path == path; });
        if (duplicate || ioctl(fd, EVIOCGBIT(EV_FF, sizeof(effects)), effects) < 0) {
            close(fd);
            continue;
        }
        ioctl(fd, EVIOCGBIT(EV_KEY, sizeof(keys)), keys);
        bool gamepad = false;
        for (unsigned key = BTN_JOYSTICK; key < BTN_DIGI; ++key)
            gamepad = gamepad || bitSet(keys, key);
        const bool rumble = bitSet(effects, FF_RUMBLE);
        if (gamepad || (!rumble && !(bitSet(effects, FF_PERIODIC) && bitSet(effects, FF_SINE)))) {
            close(fd);
            continue;
        }
        devices.push_back({fd, -1, rumble, path});
    }
    closedir(directory);
}

bool desktopHapticSupported()
{
    desktopHapticInitialize();
    return !devices.empty();
}

void desktopHapticStop()
{
    for (auto &device : devices) {
        if (device.effect < 0) continue;
        input_event event{};
        event.type = EV_FF;
        event.code = device.effect;
        event.value = 0;
        const ssize_t written = write(device.fd, &event, sizeof(event));
        (void)written;
    }
}

void desktopHapticDispose()
{
    desktopHapticStop();
    for (auto &device : devices) {
        if (device.effect >= 0) ioctl(device.fd, EVIOCRMFF, device.effect);
        close(device.fd);
    }
    devices.clear();
    nextScan = {};
}

void desktopHapticVibrate(double duration, double amplitude, double sharpness)
{
    if (duration <= 0 || amplitude <= 0) { desktopHapticStop(); return; }
    desktopHapticInitialize();
    for (auto iterator = devices.begin(); iterator != devices.end();) {
        auto &device = *iterator;
        ff_effect effect{};
        effect.id = device.effect;
        effect.replay.length = static_cast<unsigned short>(std::min(65535.0, std::max(1.0, duration * 1000)));
        if (device.rumble) {
            effect.type = FF_RUMBLE;
            effect.u.rumble.strong_magnitude = static_cast<unsigned short>(amplitude * 65535);
            effect.u.rumble.weak_magnitude = static_cast<unsigned short>(amplitude * sharpness * 65535);
        } else {
            effect.type = FF_PERIODIC;
            effect.u.periodic.waveform = FF_SINE;
            effect.u.periodic.period = static_cast<unsigned short>(25 - sharpness * 20);
            effect.u.periodic.magnitude = static_cast<short>(amplitude * 32767);
        }
        if (ioctl(device.fd, EVIOCSFF, &effect) >= 0) {
            device.effect = effect.id;
            input_event play{};
            play.type = EV_FF;
            play.code = effect.id;
            play.value = 1;
            if (write(device.fd, &play, sizeof(play)) == sizeof(play)) { ++iterator; continue; }
        }
        if (errno != ENODEV && errno != EIO && errno != EBADF) { ++iterator; continue; }
        close(device.fd);
        iterator = devices.erase(iterator);
    }
}

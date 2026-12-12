## extension-haptics

![](https://img.shields.io/github/repo-size/LimeExtensions/extension-haptics) ![](https://badgen.net/github/open-issues/LimeExtensions/extension-haptics) ![](https://badgen.net/badge/license/MIT/green)

A Haxe/[Lime](https://lime.openfl.org) extension that implements Haptic Feedback effects on Android and iOS Devices.

### Installation

You can install it through `Haxelib`
```bash
haxelib install extension-haptics
```
Or through `Git`, if you want the latest updates
```bash
haxelib git extension-haptics https://github.com/LimeExtensions/extension-haptics.git
```

## Usage

```haxe
import extension.haptics.Haptic;

// Initialize the haptic system
Haptic.initialize();

// Trigger a oneshot vibration
Haptic.vibrateOneShot(0.5, 0.75); // 0.5 seconds duration, 75% intensity

// Trigger a pattern vibration
Haptic.vibratePattern([0.2, 0.4, 0.2], [1.0, 0.5, 0.8]); // Durations and amplitudes

// Dispose of the haptic system
Haptic.dispose();
```

## Licensing

**extension-haptics** is made available under the **MIT License**. Check [LICENSE](./LICENSE) for more information.


## Device backends

Call Haptic.initialize(), vibrateOneShot(), vibratePattern(), stop(), isSupported(), and dispose()
from the application's main/input thread. Durations are seconds and intensity and
sharpness are in the range 0 to 1. Zero intensity is a pause.

- Android uses the system vibrator. API 26+ supports amplitude waveforms. Older
  devices receive timed on/off waveforms.
- iOS uses Core Haptics on supported hardware. stop() stops the current player.
- Windows uses InputHapticsManager for the input device most recently used by
  the calling thread. Building this backend requires MSVC and Windows SDK headers
  declaring that API (SDK 28000 or later). Earlier SDKs build a no-op backend.
  Unsupported Windows versions and absent haptic hardware are handled gracefully.
  Windows selects an appropriate discrete waveform and falls back to default
  intensity when adjustable intensity is unavailable.
- macOS 10.11+ uses AppKit trackpad feedback. Sharpness selects alignment, generic,
  or level-change feedback. The OS controls duration and strength. Feedback depends
  on the current trackpad, finger contact, and system settings.
- Linux uses accessible /dev/input/event* devices with FF_RUMBLE or
  FF_PERIODIC/FF_SINE. Joystick/gamepad devices are excluded. Device permissions
  are respected. Continuous segments are limited to 65.535 seconds by the kernel
  format. New devices are checked at most once per two seconds.
- Emscripten and JavaScript browsers use navigator.vibrate. User activation and
  browser support are required. Browser vibration provides on/off timing, with
  each segment limited to ten seconds by this backend. Unsupported browsers safely
  ignore effects.

Desktop patterns schedule segments on Haxe's application event loop. A new pattern,
stop(), or dispose() cancels previous scheduled effects. Windows and macOS feedback
is discrete, so each segment requests one OS effect. Haptic.isSupported()
reports backend/device availability. On macOS a performer does not guarantee that the
current hardware can vibrate.

Gamepad rumble uses Lime's gamepad API independently of this extension.

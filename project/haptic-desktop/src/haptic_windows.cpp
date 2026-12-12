#include "haptic_desktop.hpp"
#if defined(_MSC_VER) && defined(__has_include)
#if __has_include(<windows.devices.haptics.h>)
#include <windows.h>
#include <roapi.h>
#include <wrl.h>
#include <wrl/wrappers/corewrappers.h>
#include <windows.devices.haptics.h>
#endif
#endif

// Older SDKs can still build the extension. The input-haptics API is optional.
#if defined(____x_ABI_CWindows_CDevices_CHaptics_CIInputHapticsManager_INTERFACE_DEFINED__)
using Microsoft::WRL::ComPtr;
using Microsoft::WRL::Wrappers::HStringReference;
using namespace ABI::Windows::Devices::Haptics;
static ComPtr<IInputHapticsManagerStatics> factory;
static ComPtr<IInputHapticsManager> manager;
static bool initializedApartment = false;
static bool attempted = false;

void desktopHapticInitialize()
{
    if (attempted) return;
    attempted = true;
    const HRESULT apartment = RoInitialize(RO_INIT_SINGLETHREADED);
    if (FAILED(apartment) && apartment != RPC_E_CHANGED_MODE) return;
    initializedApartment = SUCCEEDED(apartment);
    RoGetActivationFactory(HStringReference(L"Windows.Devices.Haptics.InputHapticsManager").Get(),
                           IID_PPV_ARGS(factory.ReleaseAndGetAddressOf()));
}

bool desktopHapticSupported()
{
    desktopHapticInitialize();
    if (!factory) return false;
    boolean supported = false;
    return SUCCEEDED(factory->IsHapticDevicePresent(&supported)) && supported;
}

void desktopHapticStop()
{
    if (manager) {
        boolean stopped = false;
        manager->TryStopFeedback(&stopped);
    }
}

void desktopHapticDispose()
{
    desktopHapticStop();
    manager.Reset();
    factory.Reset();
    if (initializedApartment) RoUninitialize();
    initializedApartment = false;
    attempted = false;
}

void desktopHapticVibrate(double duration, double amplitude, double sharpness)
{
    desktopHapticInitialize();
    if (!factory || duration <= 0 || amplitude <= 0) { desktopHapticStop(); return; }
    manager.Reset();
    if (FAILED(factory->GetForCurrentThread(manager.GetAddressOf())) || !manager) return;
    boolean sent = false;
    // Waveform zero asks Windows to select an appropriate effect for the input device.
    manager->TrySendHapticWaveformWithIntensity(0, 0, amplitude, &sent);
    if (!sent) manager->TrySendHapticWaveform(0, 0, &sent);
}
#else
void desktopHapticInitialize() {}
void desktopHapticDispose() {}
bool desktopHapticSupported() { return false; }
void desktopHapticStop() {}
void desktopHapticVibrate(double, double, double) {}
#endif

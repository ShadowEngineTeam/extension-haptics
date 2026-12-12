#pragma once
void desktopHapticInitialize();
void desktopHapticDispose();
bool desktopHapticSupported();
void desktopHapticStop();
void desktopHapticVibrate(double duration, double amplitude, double sharpness);

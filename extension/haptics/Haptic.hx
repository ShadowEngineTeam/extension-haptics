package extension.haptics;

#if android
import extension.haptics.android.HapticAndroid;
#elseif ios
import extension.haptics.ios.HapticIOS;
#end

#if emscripten
@:cppFileCode('#include <emscripten.h>

static void haptics_web_vibrate(int milliseconds)
{
	MAIN_THREAD_ASYNC_EM_ASM({
		try {
			if (typeof navigator.vibrate === "function" &&
				(!navigator.userActivation || navigator.userActivation.hasBeenActive))
				navigator.vibrate($0);
		} catch (e) {}
	}, milliseconds);
}

static void haptics_web_rumble(double low, double high, int milliseconds)
{
	MAIN_THREAD_ASYNC_EM_ASM({
		try {
			if (typeof navigator.getGamepads !== "function") return;
			var pads = navigator.getGamepads();
			for (var i = 0; i < pads.length; ++i) {
				var pad = pads[i];
				if (!pad || !pad.connected) continue;
				var actuator = pad.vibrationActuator;
				var effect;
				if (actuator && typeof actuator.playEffect === "function")
					effect = actuator.playEffect("dual-rumble", {
						startDelay: 0, duration: $2, strongMagnitude: $0, weakMagnitude: $1
					});
				else if (pad.hapticActuators && pad.hapticActuators.length &&
					typeof pad.hapticActuators[0].pulse === "function")
					effect = pad.hapticActuators[0].pulse(Math.max($0, $1), $2);
				if (effect && typeof effect.catch === "function") effect.catch(function() {});
			}
		} catch (e) {}
	}, low, high, milliseconds);
}

static void haptics_web_pattern(const char *json)
{
	// Synchronous proxy keeps the Haxe string alive until it has been copied.
	MAIN_THREAD_EM_ASM({
		try {
			if (typeof navigator.vibrate === "function" &&
				(!navigator.userActivation || navigator.userActivation.hasBeenActive))
				navigator.vibrate(JSON.parse(UTF8ToString($0)));
		} catch (e) {}
	}, json);
}')
#end

/**
 * This class provides a cross-platform interface for haptic feedback functionality.
 */
class Haptic
{
	/**
	 * Initializes the haptic system for the current platform.
	 * 
	 * This method delegates to the platform-specific implementation:
	 * - Android: Calls `HapticAndroid.initialize()`.
	 * - iOS: Calls `HapticIOS.initialize()`.
	 */
	public static function initialize():Void
	{
		#if android
		HapticAndroid.initialize();
		#elseif ios
		HapticIOS.initialize();
		#end
	}

	/**
	 * Disposes of the haptic system for the current platform.
	 * 
	 * This method delegates to the platform-specific implementation:
	 * - Android: Calls `HapticAndroid.dispose()`.
	 * - iOS: Calls `HapticIOS.dispose()`.
	 */
	public static function dispose():Void
	{
		#if android
		HapticAndroid.dispose();
		#elseif ios
		HapticIOS.dispose();
		#elseif emscripten
		vibrateWebOneShot(0, 0, 0);
		rumbleGamepads(0, 0, 0);
		#end
	}

	/**
	 * Triggers a one-shot vibration with the specified duration, amplitude, and sharpness.
	 * 
	 * This method converts the platform-agnostic inputs into platform-specific formats:
	 * - Android: Converts duration to milliseconds and amplitude to a scale of 1-255.
	 * - iOS: Uses duration in seconds, amplitude and sharpness as floats between 0 and 1.
	 * 
	 * @param duration The duration of the vibration in seconds (platform-agnostic).
	 * @param amplitude The intensity of the vibration (0.0 to 1.0).
	 * @param sharpness The sharpness of the vibration (0.0 to 1.0, iOS only).
	 */
	public static function vibrateOneShot(duration:Float, amplitude:Float, sharpness:Float):Void
	{
		#if android
		HapticAndroid.vibrateOneShot(Math.floor(duration * 1000), Math.floor(Math.max(1, Math.min(255, amplitude * 255))));
		#elseif ios
		HapticIOS.vibrateOneShot(duration, Math.max(0, Math.min(1, amplitude)), Math.max(0, Math.min(1, sharpness)));
		#elseif emscripten
		vibrateWebOneShot(duration, amplitude, sharpness);
		#end
	}

	/**
	 * Triggers a pattern vibration defined by arrays of durations, amplitudes, and sharpness values.
	 * 
	 * This method converts the platform-agnostic inputs into platform-specific formats:
	 * - Android: Converts durations to milliseconds and amplitudes to a scale of 1-255.
	 * - iOS: Uses durations in seconds and amplitudes and sharpness values as floats between 0 and 1.
	 * 
	 * @param durations An array of vibration durations in seconds (platform-agnostic).
	 * @param amplitudes An array of vibration intensities (0.0 to 1.0).
	 * @param sharpnesses An array of vibration sharpness values (0.0 to 1.0, iOS only).
	 */
	public static function vibratePattern(durations:Array<Float>, amplitudes:Array<Float>, sharpnesses:Array<Float>):Void
	{
		#if android
		final intTimings:Array<Int> = [0]; // The first element is the delay.

		for (i in 0...durations.length)
			intTimings.push(Math.floor(durations[i] * 1000));

		final intAmplitudes:Array<Int> = [0]; // Since the first element is the delay, it won't have an amplitude.

		for (i in 0...amplitudes.length)
			intAmplitudes.push(Math.floor(Math.max(1, Math.min(255, amplitudes[i] * 255))));

		HapticAndroid.vibratePattern(intTimings, intAmplitudes);
		#elseif ios
		final singleAmplitudes:Array<Single> = [];

		for (i in 0...amplitudes.length)
			singleAmplitudes[i] = (amplitudes[i] : Single);

		final singleSharpnesses:Array<Single> = [];

		for (i in 0...sharpnesses.length)
			singleSharpnesses[i] = (sharpnesses[i] : Single);

		HapticIOS.vibratePattern(durations, singleAmplitudes, singleSharpnesses);
		#elseif emscripten
		vibrateWebPattern(durations, amplitudes);
		#end
	}

	static function vibrateWebPattern(durations:Array<Float>, amplitudes:Array<Float>):Void
	{
		#if emscripten
		if (durations == null || amplitudes == null || durations.length != amplitudes.length)
			return;
		final pattern:Array<Int> = [];
		var on:Bool = true;
		for (i in 0...durations.length)
		{
			if (!Math.isFinite(durations[i]) || !Math.isFinite(amplitudes[i]) || durations[i] < 0)
				return;
			final active:Bool = amplitudes[i] > 0;
			final milliseconds:Int = Math.ceil(Math.min(durations[i], 10) * 1000);
			if (pattern.length == 0 || active != on)
			{
				if (pattern.length == 0 && !active)
					pattern.push(0);
				pattern.push(milliseconds);
				on = active;
			}
			else
				pattern[pattern.length - 1] += milliseconds;
			if (pattern.length >= 99)
				break;
		}
		final json:String = haxe.Json.stringify(pattern);
		untyped __cpp__('haptics_web_pattern({0}.utf8_str())', json);
		#end
	}

	static function vibrateWebOneShot(duration:Float, amplitude:Float, sharpness:Float):Void
	{
		#if emscripten
		if (!Math.isFinite(duration) || !Math.isFinite(amplitude) || duration < 0)
			return;
		final milliseconds:Int = Math.ceil(Math.min(duration, 10) * 1000);
		untyped __cpp__('haptics_web_vibrate({0})', amplitude > 0 ? milliseconds : 0);
		#end
	}

	/**
	 * Rumbles connected browser gamepads for duration seconds, with motor strengths from 0 to 1.
	 * Browser access is dispatched to the main browser thread, including in pthread builds.
	 * Unsupported actuators and rejected effects are ignored. Other targets do nothing.
	 */
	public static function rumbleGamepads(duration:Float, low:Float, high:Float):Void
	{
		#if emscripten
		if (!Math.isFinite(duration) || !Math.isFinite(low) || !Math.isFinite(high) || duration < 0)
			return;
		final milliseconds:Int = Math.ceil(Math.min(duration, 10) * 1000);
		untyped __cpp__('haptics_web_rumble({0}, {1}, {2})', Math.max(0, Math.min(1, low)), Math.max(0, Math.min(1, high)), milliseconds);
		#end
	}
}

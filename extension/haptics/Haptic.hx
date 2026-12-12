package extension.haptics;

#if android
import extension.haptics.android.HapticAndroid;
#elseif ios
import extension.haptics.ios.HapticIOS;
#elseif (emscripten || js)
import extension.haptics.web.HapticWeb;
#elseif (cpp && desktop)
import extension.haptics.desktop.HapticDesktop;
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
		#elseif (cpp && desktop)
		HapticDesktop.initialize();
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
		#elseif (emscripten || js)
		HapticWeb.vibrateOneShot(0, 0, 0);
		#elseif (cpp && desktop)
		HapticDesktop.dispose();
		#end
	}

	/** Backend/device availability. Browser APIs cannot confirm physical vibration. */
	public static function isSupported():Bool
	{
		#if android
		return HapticAndroid.isSupported();
		#elseif ios
		return HapticIOS.hapticSupported();
		#elseif (emscripten || js)
		return HapticWeb.isSupported();
		#elseif (cpp && desktop)
		return HapticDesktop.isSupported();
		#else
		return false;
		#end
	}

	/** Stops the current effect or scheduled pattern. */
	public static function stop():Void
	{
		#if android
		HapticAndroid.stop();
		#elseif ios
		HapticIOS.hapticStop();
		#elseif (emscripten || js)
		HapticWeb.vibrateOneShot(0, 0, 0);
		#elseif (cpp && desktop)
		HapticDesktop.stop();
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
		if (!Math.isFinite(duration) || !Math.isFinite(amplitude) || !Math.isFinite(sharpness) || duration < 0)
			return;
		if (duration == 0 || amplitude <= 0)
		{
			stop();
			return;
		}
		amplitude = Math.min(1, amplitude);
		sharpness = Math.max(0, Math.min(1, sharpness));
		#if android
		HapticAndroid.vibrateOneShot(Math.ceil(Math.min(duration, 2147483) * 1000), Math.floor(Math.max(1, Math.min(255, amplitude * 255))));
		#elseif ios
		HapticIOS.vibrateOneShot(duration, Math.max(0, Math.min(1, amplitude)), Math.max(0, Math.min(1, sharpness)));
		#elseif (emscripten || js)
		HapticWeb.vibrateOneShot(duration, amplitude, sharpness);
		#elseif (cpp && desktop)
		HapticDesktop.vibrateOneShot(duration, amplitude, sharpness);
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
		if (durations == null || amplitudes == null || sharpnesses == null ||
			durations.length != amplitudes.length || durations.length != sharpnesses.length)
			return;
		if (durations.length == 0)
		{
			stop();
			return;
		}
		for (i in 0...durations.length)
			if (!Math.isFinite(durations[i]) || durations[i] < 0 ||
				!Math.isFinite(amplitudes[i]) || !Math.isFinite(sharpnesses[i]))
				return;
		if (!Lambda.exists(durations, (duration:Float) -> duration > 0) ||
			!Lambda.exists(amplitudes, (amplitude:Float) -> amplitude > 0))
		{
			stop();
			return;
		}
		amplitudes = [for (amplitude in amplitudes) Math.max(0, Math.min(1, amplitude))];
		sharpnesses = [for (sharpness in sharpnesses) Math.max(0, Math.min(1, sharpness))];
		#if android
		final intTimings:Array<Int> = [0]; // The first element is the delay.

		for (i in 0...durations.length)
			intTimings.push(Math.ceil(Math.min(durations[i], 2147483) * 1000));

		final intAmplitudes:Array<Int> = [0]; // Since the first element is the delay, it won't have an amplitude.

		for (i in 0...amplitudes.length)
			intAmplitudes.push(amplitudes[i] <= 0 ? 0 : Math.floor(Math.max(1, amplitudes[i] * 255)));

		HapticAndroid.vibratePattern(intTimings, intAmplitudes);
		#elseif ios
		final singleAmplitudes:Array<Single> = [];

		for (i in 0...amplitudes.length)
			singleAmplitudes[i] = (amplitudes[i] : Single);

		final singleSharpnesses:Array<Single> = [];

		for (i in 0...sharpnesses.length)
			singleSharpnesses[i] = (sharpnesses[i] : Single);

		HapticIOS.vibratePattern(durations, singleAmplitudes, singleSharpnesses);
		#elseif (emscripten || js)
		HapticWeb.vibratePattern(durations, amplitudes);
		#elseif (cpp && desktop)
		HapticDesktop.vibratePattern(durations, amplitudes, sharpnesses);
		#end
	}

}

package extension.haptics.web;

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


/** Browser haptics dispatched to the browser thread. */
class HapticWeb
{
	public static function vibratePattern(durations:Array<Float>, amplitudes:Array<Float>):Void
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

	public static function vibrateOneShot(duration:Float, amplitude:Float, sharpness:Float):Void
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


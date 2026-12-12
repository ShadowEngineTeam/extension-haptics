package extension.haptics.web;

#if emscripten
@:cppFileCode('#include <emscripten.h>

static int haptics_web_supported()
{
	return MAIN_THREAD_EM_ASM_INT({
		return typeof navigator !== "undefined" && typeof navigator.vibrate === "function";
	});
}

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
	public static function isSupported():Bool
	{
		#if emscripten
		return untyped __cpp__('haptics_web_supported() != 0');
		#elseif js
		return js.Syntax.code("typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function'");
		#else
		return false;
		#end
	}

	public static function vibratePattern(durations:Array<Float>, amplitudes:Array<Float>):Void
	{
		#if (emscripten || js)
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
		#if emscripten
		untyped __cpp__('haptics_web_pattern({0}.utf8_str())', json);
		#elseif js
		try
		{
			js.Syntax.code("typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function' && (!navigator.userActivation || navigator.userActivation.hasBeenActive) && navigator.vibrate(JSON.parse({0}))", json);
		}
		catch (_:Dynamic) {}
		#end
		#end
	}

	public static function vibrateOneShot(duration:Float, amplitude:Float, sharpness:Float):Void
	{
		#if (emscripten || js)
		if (!Math.isFinite(duration) || !Math.isFinite(amplitude) || duration < 0)
			return;
		final milliseconds:Int = Math.ceil(Math.min(duration, 10) * 1000);
		#if emscripten
		untyped __cpp__('haptics_web_vibrate({0})', amplitude > 0 ? milliseconds : 0);
		#elseif js
		try
		{
			js.Syntax.code("typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function' && (!navigator.userActivation || navigator.userActivation.hasBeenActive) && navigator.vibrate({0})", amplitude > 0 ? milliseconds : 0);
		}
		catch (_:Dynamic) {}
		#end
		#end
	}

}

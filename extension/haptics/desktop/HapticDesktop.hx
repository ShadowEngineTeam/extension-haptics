package extension.haptics.desktop;

#if (cpp && desktop)
@:buildXml('<include name="${haxelib:extension-haptics}/project/haptic-desktop/Build.xml" />')
@:headerInclude('haptic_desktop.hpp')
class HapticDesktop
{
	static var timer:Null<haxe.Timer>;
	static var generation:Int = 0;

	public static function initialize():Void
		untyped __cpp__('desktopHapticInitialize()');

	public static function isSupported():Bool
		return untyped __cpp__('desktopHapticSupported()');

	public static function stop():Void
	{
		generation++;
		if (timer != null)
		{
			timer.stop();
			timer = null;
		}
		untyped __cpp__('desktopHapticStop()');
	}

	public static function dispose():Void
	{
		stop();
		untyped __cpp__('desktopHapticDispose()');
	}

	public static function vibrateOneShot(duration:Float, amplitude:Float, sharpness:Float):Void
		vibratePattern([duration], [amplitude], [sharpness]);

	public static function vibratePattern(durations:Array<Float>, amplitudes:Array<Float>, sharpnesses:Array<Float>):Void
	{
		stop();
		final token:Int = generation;
		final timings:Array<Float> = durations.copy();
		final strengths:Array<Float> = amplitudes.copy();
		final textures:Array<Float> = sharpnesses.copy();
		var index:Int = 0;
		function next():Void
		{
			if (token != generation)
				return;
			while (index < timings.length && timings[index] == 0)
				index++;
			if (index >= timings.length)
			{
				timer = null;
				untyped __cpp__('desktopHapticStop()');
				return;
			}
			final duration:Float = Math.min(timings[index], 2147483);
			final amplitude:Float = Math.max(0, Math.min(1, strengths[index]));
			final sharpness:Float = Math.max(0, Math.min(1, textures[index]));
			index++;
			untyped __cpp__('desktopHapticVibrate({0}, {1}, {2})', duration, amplitude, sharpness);
			timer = haxe.Timer.delay(next, Math.ceil(duration * 1000));
		}
		next();
	}
}
#end

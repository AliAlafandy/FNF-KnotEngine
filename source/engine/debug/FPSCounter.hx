package engine.debug;

import flixel.FlxG;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.system.System as OpenFlSystem;
import lime.system.System as LimeSystem;

/**
	The FPS class provides an easy-to-use monitor to display
	the current frame rate of an OpenFL project
**/
#if cpp
#if windows
@:cppFileCode('#include <windows.h>')
#elseif (ios || mac)
@:cppFileCode('#include <mach-o/arch.h>')
#else
@:headerInclude('sys/utsname.h')
#end
#end
class FPSCounter extends TextField
{
	/**
		The current frame rate, expressed using frames-per-second
	**/
	public var currentFPS(default, null):Int;

	/**
		The current memory usage (WARNING: this is NOT your total program memory usage, rather it shows the garbage collector memory)
	**/
	public var memoryMegas(get, never):Float;

	@:noCompletion private var times:Array<Float>;

	public var os:String = '';

	public var engineVersion:String = '';

	public function new(x:Float = 10, y:Float = 10, color:Int = 0x000000)
	{
		super();

		if (LimeSystem.platformName == LimeSystem.platformVersion || LimeSystem.platformVersion == null)
			os = '\nOS: ${LimeSystem.platformName}' #if cpp + ' ${getArch() != 'Unknown' ? getArch() : ''}' #end;
		else
			os = '\nOS: ${LimeSystem.platformName}' #if cpp + ' ${getArch() != 'Unknown' ? getArch() : ''}' #end + ' - ${LimeSystem.platformVersion}';

		engineVersion = '\nKnot Engine v${funkin.states.MainMenuState.knotEngineVersion}';
		
		positionFPS(x, y);

		currentFPS = 0;
		selectable = false;
		mouseEnabled = false;
		defaultTextFormat = new TextFormat("_sans", 14, color);
		width = FlxG.width;
		multiline = true;
		text = "FPS: ";

		times = [];
	}

	var deltaTimeout:Float = 0.0;

	// Event Handlers
	private override function __enterFrame(deltaTime:Float):Void
	{
		// prevents the overlay from updating every frame, why would you need to anyways
		if (deltaTimeout > 1000) {
			deltaTimeout = 0.0;
			return;
		}

		final now:Float = haxe.Timer.stamp() * 1000;
		times.push(now);
		while (times[0] < now - 1000) times.shift();

		currentFPS = times.length < FlxG.updateFramerate ? times.length : FlxG.updateFramerate;		
		updateText();
		deltaTimeout += deltaTime;
	}

	public static var plugins:Array<Void->Null<String>> = [];
	public dynamic function updateText():Void // so people can override it in hscript
	{
		var str:String = 'FPS: $currentFPS';
		str += '\nMemory: ${flixel.util.FlxStringUtil.formatBytes(memoryMegas)}';
		// str += os;
		str += engineVersion;

		if (ClientPrefs.data.showStateInfo)
		{
			var className:String = Type.getClassName(Type.getClass(FlxG.state));
			str += '\n$className';

			for (fun in plugins.copy()) {
				try {
					final pluginStr:Null<String> = fun();
					if (pluginStr != null && pluginStr.length > 0) str += '\n$pluginStr';
				} catch (e) {
					trace('Error on debug display plugin: $e');
					plugins.remove(fun);
				}
			}
		}

		text = str;

		switch (ClientPrefs.data.themes) {
			case 'Base Game':
				textColor = 0xFFFFFFFF;

			case 'Knot Engine':
				textColor = 0xFF0000FF;
		}
		
		if (currentFPS < FlxG.drawFramerate * 0.5)
			textColor = 0xFFFF0000;
	}

	inline function get_memoryMegas():Float
		return cast(OpenFlSystem.totalMemory, UInt);

	public inline function positionFPS(X:Float, Y:Float, ?scale:Float = 1){
		scaleX = scaleY = #if android (scale > 1 ? scale : 1) #else (scale < 1 ? scale : 1) #end;
		x = FlxG.game.x + X;
		y = FlxG.game.y + Y;
	}

	#if cpp
	#if windows
	@:functionCode('
		// Report the architecture of this executable, not the host OS.
		// GetSystemInfo() can return x64 while an x86 process runs under WOW64.
		return sizeof(void*) == 4 ? ::String("x86") : ::String("x86_64");
	')
	#elseif (ios || mac)
	@:functionCode('
		const NXArchInfo *archInfo = NXGetLocalArchInfo();
    	return ::String(archInfo == NULL ? "Unknown" : archInfo->name);
	')
	#else
	@:functionCode('
		// uname() reports the kernel architecture, which is misleading for
		// 32-bit binaries on a 64-bit Linux install. Use pointer width instead.
		return sizeof(void*) == 4 ? ::String("x86") : ::String("x86_64");
	')
	#end
	@:noCompletion
	private function getArch():String
	{
		return "Unknown";
	}
	#end
}

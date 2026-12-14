package funkin.data.backend;

#if sys
import sys.FileSystem;
#end
import haxe.io.Path;
import moonchart.backend.FormatDetector;
import moonchart.formats.BasicFormat;

typedef ConvertResult =
{
	var success:Bool;
	var message:String;
}

class ChartConverter
{
	public static inline var TARGET:String = 'FNF_KNOT';
	public static inline var SAVES_DIR:String = 'saves';

	static var hidden:Array<String> = [];
	static var friendly:Map<String, String> = [
		'FNF_LEGACY' => 'Legacy',
		'FNF_LEGACY_PSYCH' => 'Psych 0.x',
		'FNF_PSYCH_V1' => 'Psych 1.0',
		'FNF_VSLICE' => 'VSlice',
		'FNF_KADE' => 'Kade',
		'FNF_MARU' => 'Maru',
		'FNF_TROLL' => 'Troll',
		'FNF_LEGACY_FPS_PLUS' => 'FPS Plus'
	];

	public static function getSources():Array<String>
	{
		var out:Array<String> = [];
		for (f in FormatDetector.getList())
		{
			var id:String = Std.string(f);
			if (id != TARGET && !hidden.contains(id))
				out.push(id);
		}
		return out;
	}

	public static function targetAvailable():Bool
	{
		for (f in FormatDetector.getList())
			if (Std.string(f) == TARGET)
				return true;
		return false;
	}

	public static function prettyName(id:String):String
	{
		if (friendly.exists(id))
			return friendly.get(id);
		return StringTools.replace(StringTools.replace(id, 'FNF_', ''), '_', ' ');
	}

	public static function describe(id:String):String
		return 'Converts a ${prettyName(id)} chart to a functional chart for Knot Engine.';

	public static function getRootDir():String
	{
		#if android
		return StorageUtil.getStorageDirectory();
		#elseif ios
		return Path.addTrailingSlash(lime.system.System.documentsDirectory);
		#else
		return Path.addTrailingSlash(Sys.getCwd());
		#end
	}

	static function findMeta(chartPath:String, fmt:String):String
	{
		#if sys
		if (fmt.indexOf('VSLICE') == -1)
			return null;

		var dir:String = Path.directory(chartPath);
		try
		{
			for (f in FileSystem.readDirectory(dir))
				if (f.toLowerCase().indexOf('metadata') != -1 && Path.extension(f).toLowerCase() == 'json')
					return Path.join([dir, f]);
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	/**
	 * @param fmt       the format the user picked in the menu (a value from getSources())
	 * @param chartPath the chart file picked from the device
	 */
	public static function convert(fmt:String, chartPath:String):ConvertResult
	{
		#if sys
		if (!targetAvailable())
			return fail('Knot Engine format ($TARGET) is not registered in Moonchart.');

		if (chartPath == null || !FileSystem.exists(chartPath))
			return fail('File not found:\n$chartPath');

		try {
			var meta:String = findMeta(chartPath, fmt);

			var files:Array<String> = [chartPath];
			if (meta != null)
				files.push(meta);

			var detected:Dynamic = null;
			try {
				detected = FormatDetector.findFormat(files);
			}
			catch (e:Dynamic) {}

			if (detected != null && Std.string(detected) != fmt)
				return fail('This file looks like a ${prettyName(Std.string(detected))} chart, not ${prettyName(fmt)}.\nPick the matching engine.');

			var source:DynamicFormat = FormatDetector.createFormatInstance(cast fmt);
			source.fromFile(chartPath, meta);

			var target:DynamicFormat = FormatDetector.createFormatInstance(cast TARGET);
			target.fromFormat(source);

			var title:String = Path.withoutExtension(Path.withoutDirectory(chartPath));
			var outDir:String = Path.join([SAVES_DIR, title]);
			if (!FileSystem.exists(SAVES_DIR))
				FileSystem.createDirectory(SAVES_DIR);
			if (!FileSystem.exists(outDir))
				FileSystem.createDirectory(outDir);

			target.save(Path.join([outDir, title]));

			return {success: true, message: 'Done! ${prettyName(fmt)} -> Knot Engine\nSaved in $outDir'};
		} catch (e:Dynamic) {
			return fail('Conversion failed:\n' + Std.string(e));
		}
		#else
		return fail('Chart converter needs a sys target.');
		#end
	}

	static inline function fail(msg:String):ConvertResult
		return {success: false, message: msg};
}

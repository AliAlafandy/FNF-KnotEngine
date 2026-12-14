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

	static var legacyFamily:Array<String> = [
		'FNF_LEGACY',
		'FNF_LEGACY_NMV',
		'FNF_LEGACY_PSYCH',
		'FNF_LEGACY_FPS_PLUS',
		'FNF_KADE',
		'FNF_MARU',
		'FNF_TROLL'
		//, TARGET
	];

	static var friendly:Map<String, String> = [
		'FNF_LEGACY' => 'Legacy',
		'FNF_LEGACY_PSYCH' => 'Psych 0.X',
		'FNF_PSYCH_V1' => 'Psych 1.0.X',
		'FNF_VSLICE' => 'V-Slice',
		'FNF_LEGACY_NMV' => 'Nightmare Vision',
		'FNF_KADE' => 'Kade',
		'FNF_MARU' => 'Maru',
		'FNF_TROLL' => 'Troll',
		'FNF_LEGACY_FPS_PLUS' => 'FPS Plus'
	];

	public static function getSources():Array<String>
	{
		var out:Array<String> = [];
		for (f in FormatDetector.getList()) {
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

	static var diffNames:Array<String> = [
		'easy',
		'normal',
		'hard',
		/*'alio',
		'etc...',*/
		'erect',
		'nightmare'
	];

	static function guessDiff(chartPath:String, fmt:String):String
	{
		if (!legacyFamily.contains(fmt))
			return null;
		var name:String = Path.withoutExtension(Path.withoutDirectory(chartPath)).toLowerCase();
		var dash:Int = name.lastIndexOf('-');
		if (dash == -1)
			return null;
		var suffix:String = name.substr(dash + 1);
		return diffNames.contains(suffix) ? suffix : null;
	}

	static function findMetas(chartPath:String):Array<String>
	{
		var out:Array<String> = [];
		#if sys
		var dir:String = Path.directory(chartPath);
		for (d in [dir, Path.directory(dir)]) {
			if (d == null || d == '' || !FileSystem.exists(d) || !FileSystem.isDirectory(d))
				continue;
			try {
				for (f in FileSystem.readDirectory(d))
				{
					var full:String = Path.join([d, f]);
					if (full != chartPath && f.toLowerCase().indexOf('meta') != -1 && Path.extension(f).toLowerCase() == 'json')
					{
						out.push(full);
						break;
					}
				}
			} catch (e:Dynamic) {}
		}
		#end
		return out;
	}

	static function hasNotes(f:DynamicFormat):Bool
	{
		try {
			var diffs:Array<String> = f.diffs;
			if (diffs == null || diffs.length == 0)
				return f.getNotes(null).length > 0;
			for (d in diffs)
				if (f.getNotes(d).length > 0)
					return true;
			return false;
		} catch (e:Dynamic) {
			return true;
		}
	}

	/**
	 * @param fmt       the format the user picked in the menu (a value from getSources())
	 * @param chartPath the chart file picked from the device
	 *
	 * No per-format rules: the chart is read as exactly the picked format, and it only counts if it
	 * parses and contains notes. Moonchart's detector is just used to give a hint when that fails,
	 * because it can't tell similar formats apart (Knot is a Psych fork and matches many of them).
	 */
	public static function convert(fmt:String, chartPath:String):ConvertResult
	{
		#if sys
		if (!targetAvailable())
			return fail('Knot Engine format ($TARGET) is not registered in Moonchart.');

		if (chartPath == null || !FileSystem.exists(chartPath))
			return fail('File not found:\n$chartPath');

		try {
			var metas:Array<String> = findMetas(chartPath);
			var diff:String = guessDiff(chartPath, fmt);
			var d:Dynamic = diff;

			var attempts:Array<String> = metas.copy();
			attempts.push(null);

			var source:DynamicFormat = null;
			var lastError:String = null;
			for (m in attempts) {
				try {
					var inst:DynamicFormat = FormatDetector.createFormatInstance(cast fmt);
					inst.fromFile(chartPath, m, d);
					if (hasNotes(inst)) {
						source = inst;
						break;
					}
					lastError = 'no notes found';
				} catch (e:Dynamic) {
					lastError = Std.string(e);
				}
			}

			if (source == null)
				return fail(readFailure(fmt, chartPath, metas, lastError));

			var target:DynamicFormat = FormatDetector.createFormatInstance(cast TARGET);
			target.fromFormat(source, d);

			var title:String = Path.withoutExtension(Path.withoutDirectory(chartPath));
			if (diff != null && title.toLowerCase().endsWith('-' + diff))
				title = title.substr(0, title.length - diff.length - 1);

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

	static function readFailure(fmt:String, chartPath:String, metas:Array<String>, err:String):String
	{
		var msg:String = 'Could not read this file as a ${prettyName(fmt)} chart.';

		try {
			var files:Array<String> = [chartPath].concat(metas);
			var det:String = Std.string(FormatDetector.findFormat(files));
			if (det != 'null' && det != fmt && det != TARGET)
				msg += '\nIt looks like a ${prettyName(det)} chart, pick that engine instead.';
			else
				msg += '\nPick the engine this chart was made for.';
		} catch (e:Dynamic) {
			msg += '\nPick the engine this chart was made for.';
		}

		if (err != null && err != 'no notes found')
			msg += '\n($err)';
		return msg;
	}

	static inline function fail(msg:String):ConvertResult
		return {success: false, message: msg};
}

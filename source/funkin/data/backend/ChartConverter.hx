package funkin.data.backend;

#if sys
import sys.FileSystem;
import sys.io.File;
#end
import haxe.io.Path;
import moonchart.backend.FormatDetector;
import moonchart.formats.BasicFormat;

typedef ConvertResult = {
	var success:Bool;
	var message:String;
}

class ChartConverter
{
	public static inline var AUTO:String = 'AUTO DETECT';

	public static function getFormats():Array<String>
	{
		var list:Array<String> = [];
		for (f in FormatDetector.getList())
			list.push(Std.string(f));
		return list;
	}

	/**
	 * @param inPath     chart file, e.g. mods/mymod/data/mysong/mysong-hard.json
	 * @param metaPath   optional meta file (needed by some formats, e.g. V-Slice metadata). Pass '' to skip.
	 * @param inFormat   a value from getFormats(), or AUTO to detect it
	 * @param outFormat  a value from getFormats()
	 * @param outDir     folder the converted files are written to
	 * @param diff       optional difficulty name (for multi-difficulty formats like V-Slice)
	 */
	public static function convert(inPath:String, metaPath:String, inFormat:String, outFormat:String, outDir:String, diff:String):ConvertResult
	{
		#if sys
		if (inPath == null || inPath.trim() == '' || !FileSystem.exists(inPath))
			return {success: false, message: 'Input file not found:\n$inPath'};

		var hasMeta:Bool = (metaPath != null && metaPath.trim() != '');
		if (hasMeta && !FileSystem.exists(metaPath))
			return {success: false, message: 'Meta file not found:\n$metaPath'};

		try {
			var inFmt:Dynamic = null;
			if (inFormat == AUTO)
			{
				var files:Array<String> = [inPath];
				if (hasMeta) files.push(metaPath);
				inFmt = FormatDetector.findFormat(files);
			}
			else
				inFmt = inFormat;

			if (inFmt == null)
				return {success: false, message: 'Could not detect the input format.\nPick it manually.'};

			var source:DynamicFormat = FormatDetector.createFormatInstance(inFmt);
			var d:Dynamic = (diff != null && diff.trim() != '') ? diff.trim() : null;
			source.fromFile(inPath, hasMeta ? metaPath : null, d);

			var target:DynamicFormat = FormatDetector.createFormatInstance(cast outFormat);
			target.fromFormat(source, d);

			if (!FileSystem.exists(outDir))
				FileSystem.createDirectory(outDir);

			var title:String = Path.withoutExtension(Path.withoutDirectory(inPath));
			target.save(Path.join([outDir, title]));

			return {success: true, message: 'Converted $inFmt -> $outFormat\nSaved to: $outDir'};
		} catch (e:Dynamic) {
			return {success: false, message: 'Conversion failed:\n' + Std.string(e)};
		}
		#else
		return {success: false, message: 'Chart converter needs a sys target.'};
		#end
	}
}
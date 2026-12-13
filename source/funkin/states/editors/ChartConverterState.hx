package funkin.states.editors;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUIButton;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUIInputText;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.backend.ChartConverter;

class ChartConverterState extends MusicBeatState
{
	var formats:Array<String> = [];

	var inFormat:String = ChartConverter.AUTO;
	var outFormat:String = '';

	var inputPath:FlxUIInputText;
	var inputMeta:FlxUIInputText;
	var inputDiff:FlxUIInputText;
	var inputOutDir:FlxUIInputText;
	var status:FlxText;

	override function create()
	{
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Chart Converter", null);
		#end

		FlxG.mouse.visible = true;

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));

		switch (ClientPrefs.data.themes)
		{
			case "Base Game":
				bg.color = 0xFF353535;

			case "Knot Engine":
				bg.color = 0xFF000035;
		}

		bg.screenCenter();
		add(bg);

		formats = ChartConverter.getFormats();
		if (formats.length < 1)
			formats = ['FNF_LEGACY'];
		outFormat = formats[0];

		var title:FlxText = new FlxText(0, 20, FlxG.width, 'CHART CONVERTER (Moonchart)', 32);
		title.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, CENTER);
		add(title);

		var x:Float = 100;
		var y:Float = 90;

		label('Input chart file', x, y);
		inputPath = new FlxUIInputText(x, y + 22, 700, 'mods/mymod/data/mysong/mysong-hard.json', 8);
		add(inputPath);

		y += 60;
		label('Meta file (optional)', x, y);
		inputMeta = new FlxUIInputText(x, y + 22, 700, '', 8);
		add(inputMeta);

		y += 60;
		label('Difficulty (optional)', x, y);
		inputDiff = new FlxUIInputText(x, y + 22, 200, '', 8);
		add(inputDiff);

		label('Output folder', x + 260, y);
		inputOutDir = new FlxUIInputText(x + 260, y + 22, 440, 'converted', 8);
		add(inputOutDir);

		y += 70;
		label('From', x, y);
		label('To', x + 360, y);

		status = new FlxText(x, 470, FlxG.width - x * 2, 'Ready.', 16);
		status.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT);
		add(status);

		var convertBtn:FlxUIButton = new FlxUIButton(x, 400, 'Convert', onConvert);
		convertBtn.resize(160, 40);
		convertBtn.color = FlxColor.LIME;
		convertBtn.label.color = FlxColor.WHITE;
		add(convertBtn);

		var inList:Array<String> = [ChartConverter.AUTO].concat(formats);
		var ddIn:FlxUIDropDownMenu = new FlxUIDropDownMenu(x, y + 22,
			FlxUIDropDownMenu.makeStrIdLabelArray(inList, true), function(id:String)
		{
			inFormat = inList[Std.parseInt(id)];
		});
		ddIn.selectedLabel = ChartConverter.AUTO;
		add(ddIn);

		var ddOut:FlxUIDropDownMenu = new FlxUIDropDownMenu(x + 360, y + 22,
			FlxUIDropDownMenu.makeStrIdLabelArray(formats, true), function(id:String)
		{
			outFormat = formats[Std.parseInt(id)];
		});
		ddOut.selectedLabel = outFormat;
		add(ddOut);

		#if mobile
		addTouchPad('NONE', 'B');
		#end

		super.create();
	}

	function label(text:String, x:Float, y:Float)
	{
		var t:FlxText = new FlxText(x, y, 0, text, 14);
		t.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.GRAY, LEFT);
		add(t);
	}

	function onConvert()
	{
		var res = ChartConverter.convert(inputPath.text, inputMeta.text, inFormat, outFormat, inputOutDir.text, inputDiff.text);
		status.color = res.success ? FlxColor.LIME : FlxColor.RED;
		status.text = res.message;
		FlxG.sound.play(Paths.sound(res.success ? 'confirmMenu' : 'cancelMenu'));
	}

	function typing():Bool
	{
		return inputPath.hasFocus || inputMeta.hasFocus || inputDiff.hasFocus || inputOutDir.hasFocus;
	}

	override function update(elapsed:Float)
	{
		if (typing())
		{
			FlxG.sound.muteKeys = [];
			FlxG.sound.volumeDownKeys = [];
			FlxG.sound.volumeUpKeys = [];
		} else {
			FlxG.sound.muteKeys = TitleState.muteKeys;
			FlxG.sound.volumeDownKeys = TitleState.volumeDownKeys;
			FlxG.sound.volumeUpKeys = TitleState.volumeUpKeys;

			if (controls.BACK)
			{
				FlxG.mouse.visible = false;
				MusicBeatState.switchState(new MasterEditorMenu());
			}
		}

		super.update(elapsed);
	}
}

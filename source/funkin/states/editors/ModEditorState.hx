package funkin.states.editors;

#if MODS_ALLOWED
import funkin.data.backend.Mods;
import funkin.states.MainMenuState;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.addons.ui.FlxInputText;

import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

/**
 * In-game Mod editor.
 *
 * It intentionally edits text files instead of trying to replace a full IDE:
 * scripts, JSON, TXT, XML and shader files can be opened, edited and saved
 * without leaving the engine. F5 returns to the game with the selected Mod
 * loaded for a quick test pass.
 */
class ModEditorState extends MusicBeatState
{
	static final EDITABLE_EXTENSIONS:Array<String> = [
		'.lua', '.hx', '.hscript', '.hxs', '.json', '.txt', '.xml', '.frag', '.vert', '.ini'
	];

	var modDirectories:Array<String> = [];
	var files:Array<String> = [];
	var selectedMod:Int = 0;
	var selectedFile:Int = 0;
	var fileTexts:FlxTypedGroup<FlxText>;
	var titleText:FlxText;
	var statusText:FlxText;
	var editor:FlxInputText;
	var currentPath:String = null;
	var dirty:Bool = false;

	override function create():Void
	{
		FlxG.camera.bgColor = 0xFF101018;

		var header:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 48, 0xFF24243A);
		add(header);

		titleText = new FlxText(16, 10, FlxG.width - 32, 'KNOTENGINE MOD EDITOR', 24);
		titleText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, LEFT);
		add(titleText);

		var listPanel:FlxSprite = new FlxSprite(0, 48).makeGraphic(330, FlxG.height - 92, 0xFF181824);
		add(listPanel);
		var editorPanel:FlxSprite = new FlxSprite(330, 48).makeGraphic(FlxG.width - 330, FlxG.height - 92, 0xFF08080D);
		add(editorPanel);

		fileTexts = new FlxTypedGroup<FlxText>();
		add(fileTexts);

		editor = new FlxInputText(350, 62, FlxG.width - 375, '', 14, FlxColor.WHITE, 0xFF11111A);
		editor.lines = 34;
		editor.callback = function(text:String, action:String)
		{
			if (action == FlxInputText.INPUT_ACTION || action == FlxInputText.PASTE_ACTION || action == FlxInputText.CUT_ACTION)
				dirty = true;
		};
		add(editor);

		statusText = new FlxText(12, FlxG.height - 38, FlxG.width - 24, '', 16);
		statusText.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT);
		add(statusText);

		loadMods();
		if (modDirectories.length > 0)
			loadFiles();
		else
			setStatus('No mods found. Create a folder in mods/ first.');

		#if mobile
		addTouchPad('UP_DOWN', 'A_B');
		#end
		super.create();
	}

	override function update(elapsed:Float):Void
	{
		if (controls.BACK)
		{
			if (dirty)
				saveFile();
			MusicBeatState.switchState(new MasterEditorMenu());
			return;
		}

		if (controls.UI_LEFT_P)
		{
			changeMod(-1);
			editor.hasFocus = false;
		}
		else if (controls.UI_RIGHT_P)
		{
			changeMod(1);
			editor.hasFocus = false;
		}
		else if (!editor.hasFocus && controls.UI_UP_P)
		{
			changeFile(-1);
		}
		else if (!editor.hasFocus && controls.UI_DOWN_P)
		{
			changeFile(1);
		}

		if (controls.ACCEPT && !editor.hasFocus)
		{
			editor.hasFocus = true;
			setStatus('Editing ' + currentPath + ' | CTRL+S save | ESC close editor');
		}

		if (FlxG.keys.justPressed.S && FlxG.keys.pressed.CONTROL)
			saveFile();

		if (FlxG.keys.justPressed.F5)
			testPlay();

		super.update(elapsed);
	}

	function loadMods():Void
	{
		modDirectories = Mods.getModDirectories();
		modDirectories.sort(function(a:String, b:String):Int return a.toLowerCase() < b.toLowerCase() ? -1 : 1);
		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
		{
			var current:Int = modDirectories.indexOf(Mods.currentModDirectory);
			if (current >= 0)
				selectedMod = current;
		}
	}

	function loadFiles():Void
	{
		files = [];
		var root:String = Paths.mods(modDirectories[selectedMod]);
		collectFiles(root, root);
		files.sort(function(a:String, b:String):Int return a.toLowerCase() < b.toLowerCase() ? -1 : 1);
		selectedFile = 0;
		refreshFileList();
		if (files.length > 0)
			openFile();
		else
			setStatus('No editable files in ' + modDirectories[selectedMod]);
	}

	function collectFiles(root:String, directory:String):Void
	{
		for (entry in FileSystem.readDirectory(directory))
		{
			var full:String = Path.join([directory, entry]);
			if (FileSystem.isDirectory(full))
				collectFiles(root, full);
			else
			{
				var extension:String = Path.extension(entry).toLowerCase();
				if (EDITABLE_EXTENSIONS.indexOf('.' + extension) >= 0)
					files.push(full.substr(root.length + 1));
			}
		}
	}

	function refreshFileList():Void
	{
		fileTexts.clear();
		for (i in 0...files.length)
		{
			var item:FlxText = new FlxText(12, 60 + i * 24, 300, files[i], 14);
			item.color = i == selectedFile ? FlxColor.YELLOW : FlxColor.WHITE;
			item.alpha = i == selectedFile ? 1 : 0.7;
			fileTexts.add(item);
		}
		titleText.text = 'KNOTENGINE MOD EDITOR  |  ' + modDirectories[selectedMod] + '  (' + files.length + ' files)';
	}

	function openFile():Void
	{
		if (files.length < 1)
			return;
		currentPath = Path.join([Paths.mods(modDirectories[selectedMod]), files[selectedFile]]);
		try
		{
			editor.text = File.getContent(currentPath);
			editor.caretIndex = editor.text.length;
			editor.hasFocus = false;
			dirty = false;
			setStatus('Opened ' + files[selectedFile] + ' | ENTER edit | CTRL+S save | F5 test play');
		}
		catch (error:Dynamic)
		{
			setStatus('Could not open file: ' + error);
		}
	}

	function saveFile():Void
	{
		if (currentPath == null)
			return;
		try
		{
			File.saveContent(currentPath, editor.text);
			dirty = false;
			setStatus('Saved ' + files[selectedFile]);
		}
		catch (error:Dynamic)
		{
			setStatus('Could not save file: ' + error);
		}
	}

	function changeMod(change:Int):Void
	{
		if (modDirectories.length < 1)
			return;
		if (dirty)
			saveFile();
		selectedMod = (selectedMod + change + modDirectories.length) % modDirectories.length;
		Mods.currentModDirectory = modDirectories[selectedMod];
		loadFiles();
	}

	function changeFile(change:Int):Void
	{
		if (files.length < 1)
			return;
		if (dirty)
			saveFile();
		selectedFile = (selectedFile + change + files.length) % files.length;
		refreshFileList();
		openFile();
	}

	function testPlay():Void
	{
		if (dirty)
			saveFile();
		Mods.currentModDirectory = modDirectories[selectedMod];
		Mods.updatedOnState = false;
		Mods.pushGlobalMods();
		setStatus('Loading ' + Mods.currentModDirectory + ' for test play...');
		MusicBeatState.switchState(new MainMenuState());
	}

	function setStatus(message:String):Void
	{
		statusText.text = message;
	}
}
#end

package funkin.states.editors;

import funkin.data.backend.StageData;
import funkin.data.objects.Character;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.addons.transition.FlxTransitionableState;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUIButton;
import flixel.addons.ui.FlxUICheckBox;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUITabMenu;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;

import openfl.utils.Assets as OpenFlAssets;
import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;

import funkin.states.TitleState;

#if sys
import sys.FileSystem;
#end

#if DISCORD_ALLOWED
import funkin.data.backend.Discord;
#end

class StageEditorState extends MusicBeatState
{
	final minZoom = 0.1;
	final maxZoom = 2;

	var gf:Character;
	var dad:Character;
	var boyfriend:Character;
	var stageJson:StageFile;

	var camGame:FlxCamera;
	public var camHUD:FlxCamera;

	var UI_stagebox:FlxUITabMenu;
	var UI_box:FlxUITabMenu;

	public function new(stageToLoad:String = 'stage', cachedJson:StageFile = null)
	{
		lastLoadedStage = stageToLoad;
		stageJson = cachedJson;
		super();
	}

	var lastLoadedStage:String;
	var camFollow:FlxObject = new FlxObject(0, 0, 1, 1);

	var helpBg:FlxSprite;
	var helpTexts:FlxSpriteGroup;
	var posTxt:FlxText;
	var selectedTxt:FlxText;
	var outputTxt:FlxText;

	var unsavedProgress:Bool = false;
	var exitConfirmTime:Float = 0;
	var ignoreEvents:Bool = false;
	var dropDowns:Array<FlxUIDropDownMenu> = [];
	var selectionSprites:FlxSpriteGroup = new FlxSpriteGroup();

	inline function mobileOn():Bool
		return #if mobile controls.mobileC #else false #end;

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		super.create();

		camGame = FlxG.camera;
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.add(camHUD, false);

		#if DISCORD_ALLOWED
		DiscordClient.changePresence('Stage Editor', 'Stage: ' + lastLoadedStage);
		#end

		if(stageJson == null) stageJson = StageData.getStageFile(lastLoadedStage);
		if(stageJson == null) stageJson = StageData.dummy();
		FlxG.camera.follow(null, LOCKON, 0);

		loadJsonAssetDirectory();
		gf = new Character(0, 0, 'gf');
		gf.visible = !(stageJson.hide_girlfriend);
		gf.scrollFactor.set(0.95, 0.95);
		dad = new Character(0, 0, 'dad');
		boyfriend = new Character(0, 0, 'bf', true);

		for (i in 0...4) {
			var spr:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.LIME);
			spr.alpha = 0.8;
			selectionSprites.add(spr);
		}

		FlxG.camera.zoom = stageJson.defaultZoom;
		repositionGirlfriend();
		repositionDad();
		repositionBoyfriend();
		var point = focusOnTarget('boyfriend');
		FlxG.camera.scroll.set(point.x - FlxG.width/2, point.y - FlxG.height/2);

		screenUI();
		editorUI();
		add(camFollow);
		addHelpScreen();

		for (basic in members)
			if(basic != null && basic != camFollow)
				basic.cameras = [camHUD];

		FlxG.mouse.visible = true;
		selectChar(1);

		#if mobile
		addTouchPad('LEFT_FULL', 'CHARACTER_EDITOR');
		addTouchPadCamera();
		#end
	}

	function charByName(name:String):Character
	{
		return switch(name) {
			case 'gf': gf;
			case 'dad': dad;
			default: boyfriend;
		}
	}

	function loadJsonAssetDirectory()
	{
		var directory:String = 'shared';
		var weekDir:String = stageJson.directory;
		if (weekDir != null && weekDir.length > 0 && weekDir != '') directory = weekDir;

		Paths.setCurrentLevel(directory);
		trace('Setting asset folder to ' + directory);
	}

	var showSelectionQuad:Bool = true;
	function addHelpScreen()
	{
		#if FLX_DEBUG
		var btn = 'F3';
		#else
		var btn = 'F2';
		#end

		var str:Array<String> = (mobileOn()) ? ["X/Y - Camera Zoom In/Out",
			"G + Arrow Buttons - Move Camera",
			"Z - Reset Camera Zoom",
			"V/D - Select Previous/Next Character",
			"Arrow Buttons/Drag - Move Character",
			"",
			"S - Toggle HUD",
			"G + S - Toggle Selection Rectangle",
			"Hold C - Move Characters and Camera 4x faster"
		] : ["E/Q - Camera Zoom In/Out",
			"J/K/L/I - Move Camera",
			"R - Reset Camera Zoom",
			"W/S - Select Previous/Next Character",
			"Arrow Keys/Mouse & Right Click - Move Character",
			"",
			'$btn - Toggle HUD',
			"F12 - Toggle Selection Rectangle",
			"Hold Shift - Move Characters and Camera 4x faster",
			"Hold Control - Move Characters pixel-by-pixel and Camera 4x slower"
		];

		helpBg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		helpBg.scale.set(FlxG.width, FlxG.height);
		helpBg.updateHitbox();
		helpBg.alpha = 0.6;
		helpBg.active = helpBg.visible = false;
		add(helpBg);

		helpTexts = new FlxSpriteGroup();
		for (i => txt in str) {
			if(txt.length < 1) continue;

			var helpText:FlxText = new FlxText(0, 0, 680, txt, 16);
			helpText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
			helpText.borderColor = FlxColor.BLACK;
			helpText.scrollFactor.set();
			helpText.borderSize = 1;
			helpText.screenCenter();
			helpText.y += ((i - str.length/2) * 32) + 16;
			helpText.active = false;
			helpTexts.add(helpText);
		}
		helpTexts.active = helpTexts.visible = false;
		add(helpTexts);
	}

	function toggleHelp()
	{
		#if mobile
		if(mobileOn() && touchPad != null)
		{
			touchPad.forEachAlive(function(button:TouchButton)
			{
				if(button.tag != 'F')
					button.visible = !button.visible;
			});
		}
		#end

		helpBg.visible = !helpBg.visible;
		helpTexts.visible = helpBg.visible;
	}

	var focusButtons:Array<FlxUIButton> = [];
	var focusTargets:Array<String> = ['dad', 'boyfriend', 'gf'];
	var focusIndex:Int = -1;
	var selectedIndex:Int = 1;

	public static function makeButton(x:Float, y:Float, label:String, width:Int, onClick:Void->Void, ?color:FlxColor, ?textColor:FlxColor):FlxUIButton
	{
		var btn:FlxUIButton = new FlxUIButton(x, y, label, onClick);
		btn.resize(width, 20);
		if(color != null) {
			btn.color = color;
			btn.label.color = (textColor != null) ? textColor : FlxColor.WHITE;
		}
		return btn;
	}

	function screenUI()
	{
		var bg:FlxSprite = new FlxSprite(0, FlxG.height - 60).makeGraphic(1, 1, FlxColor.BLACK);
		bg.alpha = 0.4;
		bg.scale.set(FlxG.width, FlxG.height - bg.y);
		bg.updateHitbox();
		add(bg);

		var tipText:FlxText = new FlxText(0, FlxG.height - 44, 300, 'Press ${(mobileOn()) ? 'F' : 'F1'} for Help', 20);
		tipText.alignment = CENTER;
		tipText.scrollFactor.set();
		tipText.screenCenter(X);
		tipText.active = false;
		add(tipText);

		var targetTxt:FlxText = new FlxText(30, FlxG.height - 56, 300, 'Select / Camera Target', 16);
		targetTxt.scrollFactor.set();
		targetTxt.active = false;
		add(targetTxt);

		var names:Array<String> = ['Opponent', 'Boyfriend', 'Girlfriend'];
		for (i in 0...focusTargets.length) {
			var idx:Int = i;
			var btn:FlxUIButton = makeButton(30 + (95 * i), FlxG.height - 32, names[i], 90, function() selectChar(idx));
			btn.scrollFactor.set();
			add(btn);
			focusButtons.push(btn);
		}

		selectedTxt = new FlxText(0, 15, 500, '', 20);
		selectedTxt.alignment = CENTER;
		selectedTxt.scrollFactor.set();
		selectedTxt.screenCenter(X);
		add(selectedTxt);

		posTxt = new FlxText(0, 50, 500, 'X: 0\nY: 0', 24);
		posTxt.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		posTxt.borderSize = 2;
		posTxt.screenCenter(X);
		add(posTxt);

		outputTxt = new FlxText(0, 0, 800, '', 24);
		outputTxt.alignment = CENTER;
		outputTxt.borderStyle = OUTLINE_FAST;
		outputTxt.borderSize = 1;
		outputTxt.screenCenter();
		outputTxt.alpha = 0;
		add(outputTxt);
	}

	function selectChar(index:Int)
	{
		selectedIndex = index;
		setFocus(index);
		updatePosTxt();
	}

	function setFocus(index:Int)
	{
		focusIndex = index;
		for (i in 0...focusButtons.length)
			focusButtons[i].color = (i == index) ? FlxColor.LIME : FlxColor.WHITE;

		if(index > -1) {
			var point = focusOnTarget(focusTargets[index]);
			camFollow.setPosition(point.x, point.y);
			FlxG.camera.target = camFollow;
		}
		else FlxG.camera.target = null;
	}

	function updatePosTxt()
	{
		var which:String = focusTargets[selectedIndex];
		var arr:Array<Dynamic> = switch(which)
		{
			case 'gf': stageJson.girlfriend;
			case 'dad': stageJson.opponent;
			default: stageJson.boyfriend;
		}
		selectedTxt.text = 'Selected: ' + ['Opponent', 'Boyfriend', 'Girlfriend'][selectedIndex];
		posTxt.text = 'X: ${arr[0]}\nY: ${arr[1]}';
	}

	function showOutput(txt:String, isError:Bool = false)
	{
		outputTxt.color = isError ? FlxColor.RED : FlxColor.WHITE;
		outputTxt.text = txt;
		outputTime = 3;

		if(isError) FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
		else FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}

	function editorUI()
	{
		var tabs = [
			{name: 'Meta', label: 'Meta'},
			{name: 'Data', label: 'Data'}
		];

		UI_stagebox = new FlxUITabMenu(null, [{name: 'Stage', label: 'Stage'}], true);
		UI_stagebox.resize(250, 100);
		UI_stagebox.x = FlxG.width - 275;
		UI_stagebox.y = 25;
		UI_stagebox.scrollFactor.set();
		UI_stagebox.cameras = [camHUD];

		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.resize(250, 340);
		UI_box.x = FlxG.width - 275;
		UI_box.y = UI_stagebox.y + UI_stagebox.height + 30;
		UI_box.scrollFactor.set();
		UI_box.cameras = [camHUD];

		add(UI_box);
		add(UI_stagebox);

		addDataTab();
		addMetaTab();
		addStageTab();

		UI_box.selected_tab_id = 'Data';
		UI_box.cameras = [camHUD];
		UI_stagebox.cameras = [camHUD];
	}

	var directoryDropDown:FlxUIDropDownMenu;
	var folderList:Array<String> = [''];
	var hideGirlfriendCheckbox:FlxUICheckBox;
	var zoomStepper:FlxUINumericStepper;
	var cameraSpeedStepper:FlxUINumericStepper;
	var camDadStepperX:FlxUINumericStepper;
	var camDadStepperY:FlxUINumericStepper;
	var camGfStepperX:FlxUINumericStepper;
	var camGfStepperY:FlxUINumericStepper;
	var camBfStepperX:FlxUINumericStepper;
	var camBfStepperY:FlxUINumericStepper;

	function camValue(arr:Array<Float>, index:Int):Float
		return (arr != null && arr.length > 1) ? arr[index] : 0;

	function addDataTab()
	{
		var tab_group = new FlxUI(null, UI_box);
		tab_group.name = 'Data';

		var objX = 10;
		tab_group.add(new FlxText(objX, 2, 150, 'Compiled Assets:'));

		folderList = [''];
		#if sys
		for (folder in FileSystem.readDirectory('assets/'))
			if(FileSystem.isDirectory('assets/$folder') && folder != 'shared' && !Mods.ignoreModFolders.contains(folder))
				folderList.push(folder);
		#end

		var saveButton:FlxUIButton = makeButton(UI_box.width - 90, UI_box.height - 60, 'Save', 70, function() {
			saveData();
		});

		directoryDropDown = new FlxUIDropDownMenu(objX, 20, FlxUIDropDownMenu.makeStrIdLabelArray(folderList, true), function(id:String)
		{
			if(ignoreEvents) return;
			var selected:String = folderList[Std.parseInt(id)];
			if(selected == null) return;

			stageJson.directory = selected;
			FlxTransitionableState.skipNextTransIn = FlxTransitionableState.skipNextTransOut = true;
			MusicBeatState.switchState(new StageEditorState(lastLoadedStage, stageJson));
		});
		setDropDown(directoryDropDown, stageJson.directory);
		dropDowns.push(directoryDropDown);

		hideGirlfriendCheckbox = new FlxUICheckBox(objX, 60, null, null, 'Hide Girlfriend?', 100);
		hideGirlfriendCheckbox.callback = function()
		{
			unsavedProgress = true;
			stageJson.hide_girlfriend = hideGirlfriendCheckbox.checked;
			gf.visible = !hideGirlfriendCheckbox.checked;
			_updateCamera();
		};
		hideGirlfriendCheckbox.checked = !gf.visible;

		tab_group.add(new FlxText(objX, 85, 200, 'Camera Offsets (X/Y):'));

		tab_group.add(new FlxText(objX, 105, 100, 'Opponent:'));
		camDadStepperX = new FlxUINumericStepper(objX, 122, 50, camValue(stageJson.camera_opponent, 0), -10000, 10000, 0);
		camDadStepperY = new FlxUINumericStepper(objX + 100, 122, 50, camValue(stageJson.camera_opponent, 1), -10000, 10000, 0);

		tab_group.add(new FlxText(objX, 150, 100, 'Girlfriend:'));
		camGfStepperX = new FlxUINumericStepper(objX, 167, 50, camValue(stageJson.camera_girlfriend, 0), -10000, 10000, 0);
		camGfStepperY = new FlxUINumericStepper(objX + 100, 167, 50, camValue(stageJson.camera_girlfriend, 1), -10000, 10000, 0);

		tab_group.add(new FlxText(objX, 195, 100, 'Boyfriend:'));
		camBfStepperX = new FlxUINumericStepper(objX, 212, 50, camValue(stageJson.camera_boyfriend, 0), -10000, 10000, 0);
		camBfStepperY = new FlxUINumericStepper(objX + 100, 212, 50, camValue(stageJson.camera_boyfriend, 1), -10000, 10000, 0);

		tab_group.add(new FlxText(objX, 245, 100, 'Camera Data:'));
		tab_group.add(new FlxText(objX, 265, 100, 'Zoom:'));
		zoomStepper = new FlxUINumericStepper(objX, 282, 0.05, stageJson.defaultZoom, minZoom, maxZoom, 2);

		tab_group.add(new FlxText(objX + 100, 265, 100, 'Speed:'));
		cameraSpeedStepper = new FlxUINumericStepper(objX + 100, 282, 0.1, stageJson.camera_speed != null ? stageJson.camera_speed : 1, 0, 10, 2);
		FlxG.camera.followLerp = 0.04 * cameraSpeedStepper.value;

		tab_group.add(saveButton);
		tab_group.add(hideGirlfriendCheckbox);
		tab_group.add(camDadStepperX);
		tab_group.add(camDadStepperY);
		tab_group.add(camGfStepperX);
		tab_group.add(camGfStepperY);
		tab_group.add(camBfStepperX);
		tab_group.add(camBfStepperY);
		tab_group.add(zoomStepper);
		tab_group.add(cameraSpeedStepper);
		tab_group.add(directoryDropDown);

		UI_box.addGroup(tab_group);
	}

	function setDropDown(dropDown:FlxUIDropDownMenu, label:String)
	{
		if(label == null) return;
		var last:Bool = ignoreEvents;
		ignoreEvents = true;
		dropDown.selectedLabel = label;
		ignoreEvents = last;
	}

	function _updateCamera()
	{
		if(focusIndex > -1) {
			var point = focusOnTarget(focusTargets[focusIndex]);
			camFollow.setPosition(point.x, point.y);
		}
	}

	var oppDropdown:FlxUIDropDownMenu;
	var gfDropdown:FlxUIDropDownMenu;
	var plDropdown:FlxUIDropDownMenu;
	var characterList:Array<String> = [];
	function addMetaTab()
	{
		var tab_group = new FlxUI(null, UI_box);
		tab_group.name = 'Meta';

		characterList = Mods.mergeAllTextsNamed('data/characterList.txt');
		#if sys
		var foldersToCheck:Array<String> = Mods.directoriesWithFile(Paths.getSharedPath(), 'characters/');
		for (folder in foldersToCheck)
			for (file in FileSystem.readDirectory(folder))
				if(file.toLowerCase().endsWith('.json'))
				{
					var charToCheck:String = file.substr(0, file.length - 5);
					if(!characterList.contains(charToCheck))
						characterList.push(charToCheck);
				}
		#end

		if(characterList.length < 1) characterList.push(''); //Prevents crash

		var objX = 10;
		var data = FlxUIDropDownMenu.makeStrIdLabelArray(characterList, true);

		function characterCallback(which:String):String->Void
		{
			return function(id:String)
			{
				if(ignoreEvents) return;
				var selected:String = characterList[Std.parseInt(id)];
				if(selected == null || selected.length < 1) return;

				swapCharacter(which, selected);
			};
		}

		oppDropdown = new FlxUIDropDownMenu(objX, 30, data, characterCallback('dad'));
		gfDropdown = new FlxUIDropDownMenu(objX, 90, data, characterCallback('gf'));
		plDropdown = new FlxUIDropDownMenu(objX, 150, data, characterCallback('boyfriend'));
		setDropDown(oppDropdown, dad.curCharacter);
		setDropDown(gfDropdown, gf.curCharacter);
		setDropDown(plDropdown, boyfriend.curCharacter);
		dropDowns.push(oppDropdown);
		dropDowns.push(gfDropdown);
		dropDowns.push(plDropdown);

		tab_group.add(new FlxText(objX, 205, 230, 'Only changes the preview, the stage file\ndoes not store characters.', 8));
		tab_group.add(new FlxText(plDropdown.x, plDropdown.y - 18, 100, 'Player:'));
		tab_group.add(plDropdown);
		tab_group.add(new FlxText(gfDropdown.x, gfDropdown.y - 18, 100, 'Girlfriend:'));
		tab_group.add(gfDropdown);
		tab_group.add(new FlxText(oppDropdown.x, oppDropdown.y - 18, 100, 'Opponent:'));
		tab_group.add(oppDropdown);

		UI_box.addGroup(tab_group);
	}

	function swapCharacter(which:String, newName:String)
	{
		var old:Character = charByName(which);
		var fresh:Character = new Character(0, 0, newName, (which == 'boyfriend'));

		switch(which) {
			case 'gf':
				gf = fresh;
				gf.scrollFactor.set(0.95, 0.95);
				gf.visible = !stageJson.hide_girlfriend;
				repositionGirlfriend();
			case 'dad':
				dad = fresh;
				repositionDad();
			default:
				boyfriend = fresh;
				repositionBoyfriend();
		}

		if(old != null) old.destroy();
		_updateCamera();
	}

	var stageDropDown:FlxUIDropDownMenu;
	var stageList:Array<String> = [''];
	function addStageTab()
	{
		var tab_group = new FlxUI(null, UI_stagebox);
		tab_group.name = 'Stage';

		var reloadStage:FlxUIButton = makeButton(140, 10, 'Reload', 100, function()
		{
			#if DISCORD_ALLOWED
			DiscordClient.changePresence('Stage Editor', 'Stage: ' + lastLoadedStage);
			#end

			stageJson = StageData.getStageFile(lastLoadedStage);
			if(stageJson == null) stageJson = StageData.dummy();
			updateStageDataUI();
			reloadCharacters();
			reloadStageDropDown();
		});

		var dummyStage:FlxUIButton = makeButton(140, 40, 'Load Template', 100, function()
		{
			#if DISCORD_ALLOWED
			DiscordClient.changePresence('Stage Editor', 'New Stage');
			#end

			stageJson = StageData.dummy();
			updateStageDataUI();
			reloadCharacters();
		}, FlxColor.RED, FlxColor.WHITE);

		stageDropDown = new FlxUIDropDownMenu(10, 30, FlxUIDropDownMenu.makeStrIdLabelArray([''], true), function(id:String)
		{
			if(ignoreEvents) return;
			var selected:String = stageList[Std.parseInt(id)];
			if(selected == null || selected.length < 1) return;

			var stagePath:String = 'stages/$selected.json';
			var path:String = Paths.getPath(stagePath, TEXT, null, true);
			#if MODS_ALLOWED
			if (FileSystem.exists(path))
			#else
			if (OpenFlAssets.exists(path))
			#end
			{
				stageJson = StageData.getStageFile(selected);
				if(stageJson == null) stageJson = StageData.dummy();
				lastLoadedStage = selected;
				#if DISCORD_ALLOWED
				DiscordClient.changePresence('Stage Editor', 'Stage: ' + lastLoadedStage);
				#end
				updateStageDataUI();
				reloadCharacters();
				reloadStageDropDown();
			} else {
				FlxG.sound.play(Paths.sound('cancelMenu'));
				reloadStageDropDown();
			}
		});
		dropDowns.push(stageDropDown);
		reloadStageDropDown();

		tab_group.add(new FlxText(stageDropDown.x, stageDropDown.y - 18, 60, 'Stage:'));
		tab_group.add(reloadStage);
		tab_group.add(dummyStage);
		tab_group.add(stageDropDown);

		UI_stagebox.addGroup(tab_group);
	}

	function updateStageDataUI()
	{
		ignoreEvents = true;

		hideGirlfriendCheckbox.checked = (stageJson.hide_girlfriend);
		gf.visible = !hideGirlfriendCheckbox.checked;
		zoomStepper.value = FlxG.camera.zoom = stageJson.defaultZoom;

		if(stageJson.camera_speed != null) cameraSpeedStepper.value = stageJson.camera_speed;
		else cameraSpeedStepper.value = 1;
		FlxG.camera.followLerp = 0.04 * cameraSpeedStepper.value;

		camDadStepperX.value = camValue(stageJson.camera_opponent, 0);
		camDadStepperY.value = camValue(stageJson.camera_opponent, 1);
		camGfStepperX.value = camValue(stageJson.camera_girlfriend, 0);
		camGfStepperY.value = camValue(stageJson.camera_girlfriend, 1);
		camBfStepperX.value = camValue(stageJson.camera_boyfriend, 0);
		camBfStepperY.value = camValue(stageJson.camera_boyfriend, 1);

		ignoreEvents = false;

		_updateCamera();
		loadJsonAssetDirectory();
	}

	function reloadCharacters()
	{
		gf.visible = !(stageJson.hide_girlfriend);
		repositionGirlfriend();
		repositionDad();
		repositionBoyfriend();

		setFocus(-1);
		var point = focusOnTarget('boyfriend');
		FlxG.camera.scroll.set(point.x - FlxG.width/2, point.y - FlxG.height/2);
		FlxG.camera.zoom = stageJson.defaultZoom;
		updatePosTxt();
	}

	function reloadStageDropDown()
	{
		stageList = [];
		#if sys
		var foldersToCheck:Array<String> = Mods.directoriesWithFile(Paths.getSharedPath(), 'stages/');
		for (folder in foldersToCheck)
			for (file in FileSystem.readDirectory(folder))
				if(file.toLowerCase().endsWith('.json'))
				{
					var stageToCheck:String = file.substr(0, file.length - '.json'.length);
					if(!stageList.contains(stageToCheck))
						stageList.push(stageToCheck);
				}
		#end

		if(stageList.length < 1) stageList.push('');
		stageDropDown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(stageList, true));
		setDropDown(stageDropDown, lastLoadedStage);
		setDropDown(directoryDropDown, stageJson.directory);
	}

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if(ignoreEvents) return;

		if(id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
		{
			unsavedProgress = true;
			if(sender == camDadStepperX || sender == camDadStepperY)
			{
				if(stageJson.camera_opponent == null) stageJson.camera_opponent = [0, 0];
				stageJson.camera_opponent[0] = camDadStepperX.value;
				stageJson.camera_opponent[1] = camDadStepperY.value;
				_updateCamera();
			}
			else if(sender == camGfStepperX || sender == camGfStepperY)
			{
				if(stageJson.camera_girlfriend == null) stageJson.camera_girlfriend = [0, 0];
				stageJson.camera_girlfriend[0] = camGfStepperX.value;
				stageJson.camera_girlfriend[1] = camGfStepperY.value;
				_updateCamera();
			}
			else if(sender == camBfStepperX || sender == camBfStepperY)
			{
				if(stageJson.camera_boyfriend == null) stageJson.camera_boyfriend = [0, 0];
				stageJson.camera_boyfriend[0] = camBfStepperX.value;
				stageJson.camera_boyfriend[1] = camBfStepperY.value;
				_updateCamera();
			}
			else if(sender == zoomStepper)
			{
				stageJson.defaultZoom = zoomStepper.value;
				FlxG.camera.zoom = stageJson.defaultZoom;
			}
			else if(sender == cameraSpeedStepper)
			{
				stageJson.camera_speed = cameraSpeedStepper.value;
				FlxG.camera.followLerp = 0.04 * stageJson.camera_speed;
			}
		}
	}

	public static function stepperFocused(stepper:FlxUINumericStepper):Bool
	{
		if(stepper == null) return false;
		@:privateAccess
		var field:Dynamic = stepper.text_field;
		return field != null && field.hasFocus == true;
	}

	function isTyping():Bool
	{
		for (stepper in [camDadStepperX, camDadStepperY, camGfStepperX, camGfStepperY, camBfStepperX, camBfStepperY, zoomStepper, cameraSpeedStepper])
			if(stepperFocused(stepper))
				return true;
		return false;
	}

	function isDropDownOpen():Bool
	{
		for (dropDown in dropDowns)
			if(dropDown.dropPanel.visible)
				return true;
		return false;
	}

	public static function setTypingKeys(typing:Bool)
	{
		if(typing) {
			FlxG.sound.muteKeys = [];
			FlxG.sound.volumeDownKeys = [];
			FlxG.sound.volumeUpKeys = [];
		} else {
			FlxG.sound.muteKeys = TitleState.muteKeys;
			FlxG.sound.volumeDownKeys = TitleState.volumeDownKeys;
			FlxG.sound.volumeUpKeys = TitleState.volumeUpKeys;
		}
	}

	function exitEditor()
	{
		setTypingKeys(false);
		FlxG.mouse.visible = false;
		MusicBeatState.switchState(new MasterEditorMenu());
		FlxG.sound.playMusic(Paths.music('freakyMenu'));
	}

	public static function wrapInt(value:Int, min:Int, max:Int):Int
	{
		var range:Int = max - min + 1;
		return min + (((value - min) % range) + range) % range;
	}

	var outputTime:Float = 0;
	override function update(elapsed:Float)
	{
		gf.update(elapsed);
		dad.update(elapsed);
		boyfriend.update(elapsed);

		super.update(elapsed);

		outputTime = Math.max(0, outputTime - elapsed);
		outputTxt.alpha = outputTime;
		exitConfirmTime = Math.max(0, exitConfirmTime - elapsed);

		var typing:Bool = isTyping();
		setTypingKeys(typing);
		if(typing) return;

		var tBack = false; var tPrev = false; var tNext = false; var tHelp = false; var tHud = false; var tQuad = false;
		var tG = false; var tC = false; var tReset = false; var tZoomIn = false; var tZoomOut = false;
		var tLeft = false; var tRight = false; var tUp = false; var tDown = false;
		var tLeftP = false; var tRightP = false; var tUpP = false; var tDownP = false;

		#if mobile
		if(touchPad != null) {
			tBack = touchPad.buttonB.justPressed;
			tPrev = touchPad.buttonV.justPressed;
			tNext = touchPad.buttonD.justPressed;
			tHelp = touchPad.buttonF.justPressed;
			tHud = touchPad.buttonS.justPressed && !touchPad.buttonG.pressed && !touchPad.buttonF.justPressed;
			tQuad = touchPad.buttonS.justPressed && touchPad.buttonG.pressed;
			tG = touchPad.buttonG.pressed;
			tC = touchPad.buttonC.pressed;
			tReset = touchPad.buttonZ.justPressed;
			tZoomIn = touchPad.buttonX.pressed;
			tZoomOut = touchPad.buttonY.pressed;
			tLeft = touchPad.buttonLeft.pressed; tRight = touchPad.buttonRight.pressed;
			tUp = touchPad.buttonUp.pressed; tDown = touchPad.buttonDown.pressed;
			tLeftP = touchPad.buttonLeft.justPressed; tRightP = touchPad.buttonRight.justPressed;
			tUpP = touchPad.buttonUp.justPressed; tDownP = touchPad.buttonDown.justPressed;
		}
		#end

		if(FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justReleased.BACK #end || tBack)
		{
			if(isDropDownOpen()) return;

			if(helpBg.visible) toggleHelp();
			else if(!unsavedProgress || exitConfirmTime > 0) exitEditor();
			else {
				exitConfirmTime = 3;
				showOutput('You have unsaved changes! Press ESC again to exit.', true);
			}
			return;
		}

		if(isDropDownOpen()) return;

		if(FlxG.keys.justPressed.W || tPrev) selectChar(wrapInt(selectedIndex - 1, 0, 2));
		else if(FlxG.keys.justPressed.S || tNext) selectChar(wrapInt(selectedIndex + 1, 0, 2));

		if(FlxG.keys.justPressed.F1 || tHelp)
			toggleHelp();

		if(#if FLX_DEBUG FlxG.keys.justPressed.F3 #else FlxG.keys.justPressed.F2 #end || tHud)
		{
			UI_box.visible = !UI_box.visible;
			UI_box.active = !UI_box.active;
			UI_stagebox.visible = UI_box.visible;
			UI_stagebox.active = UI_box.active;

			#if mobile
			if(mobileOn() && touchPad != null)
			{
				touchPad.forEachAlive(function(button:TouchButton)
				{
					if(button.tag != 'S')
						button.visible = !button.visible;
				});
			}
			#end
		}

		if(FlxG.keys.justPressed.F12 || tQuad)
			showSelectionQuad = !showSelectionQuad;

		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		if(FlxG.keys.pressed.SHIFT || tC) shiftMult = 4;
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.25;

		// CAMERA CONTROLS
		var camX:Float = 0;
		var camY:Float = 0;
		var camMove:Float = elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.J || (tLeft && tG)) camX -= camMove;
		if (FlxG.keys.pressed.K || (tDown && tG)) camY += camMove;
		if (FlxG.keys.pressed.L || (tRight && tG)) camX += camMove;
		if (FlxG.keys.pressed.I || (tUp && tG)) camY -= camMove;

		if(camX != 0 || camY != 0)
		{
			FlxG.camera.scroll.x += camX;
			FlxG.camera.scroll.y += camY;
			if(FlxG.camera.target != null) FlxG.camera.target = null;
			if(focusIndex > -1) setFocus(-1);
		}

		if(FlxG.keys.justPressed.R || (tReset && !FlxG.keys.pressed.CONTROL))
			FlxG.camera.zoom = stageJson.defaultZoom;
		else if (FlxG.keys.pressed.E || tZoomIn)
			FlxG.camera.zoom = Math.min(maxZoom, FlxG.camera.zoom + elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);
		else if (FlxG.keys.pressed.Q || tZoomOut)
			FlxG.camera.zoom = Math.max(minZoom, FlxG.camera.zoom - elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);

		// CHARACTER X/Y
		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		if(FlxG.keys.pressed.SHIFT || tC) shiftMult = 4;
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.2;

		var moveX:Float = 0;
		var moveY:Float = 0;
		if (FlxG.keys.justPressed.LEFT || (tLeftP && !tG)) moveX -= 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.RIGHT || (tRightP && !tG)) moveX += 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.UP || (tUpP && !tG)) moveY -= 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.DOWN || (tDownP && !tG)) moveY += 5 * shiftMult * ctrlMult;

		if(FlxG.mouse.pressedRight && (FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0))
		{
			moveX += FlxG.mouse.deltaScreenX * ctrlMult;
			moveY += FlxG.mouse.deltaScreenY * ctrlMult;
			_updateCamera();
		}

		if(moveX != 0 || moveY != 0)
		{
			var which:String = focusTargets[selectedIndex];
			var char:Character = charByName(which);
			unsavedProgress = true;

			char.x = Math.round(char.x + moveX);
			char.y = Math.round(char.y + moveY);

			var posX:Float = char.x - char.positionArray[0];
			var posY:Float = char.y - char.positionArray[1];
			switch(which) {
				case 'boyfriend':
					stageJson.boyfriend[0] = posX;
					stageJson.boyfriend[1] = posY;
				case 'gf':
					stageJson.girlfriend[0] = posX;
					stageJson.girlfriend[1] = posY;
				case 'dad':
					stageJson.opponent[0] = posX;
					stageJson.opponent[1] = posY;
			}
			updatePosTxt();
		}
	}

	override function draw()
	{
		if(persistentDraw || subState == null)
		{
			if(gf.visible) gf.draw();
			if(dad.visible) dad.draw();
			if(boyfriend.visible) boyfriend.draw();

			if(showSelectionQuad) {
				var selected:Character = charByName(focusTargets[selectedIndex]);
				if(selected.visible) drawDebugOnCamera(selected);
			}
		}

		super.draw();
	}

	function focusOnTarget(target:String)
	{
		var focusPoint:FlxPoint = FlxPoint.weak(0, 0);
		switch(target)
		{
			case 'boyfriend':
				focusPoint.x += boyfriend.getMidpoint().x - boyfriend.cameraPosition[0] - 100;
				focusPoint.y += boyfriend.getMidpoint().y + boyfriend.cameraPosition[1] - 100;
				if(stageJson.camera_boyfriend != null && stageJson.camera_boyfriend.length > 1)
				{
					focusPoint.x += stageJson.camera_boyfriend[0];
					focusPoint.y += stageJson.camera_boyfriend[1];
				}
			case 'dad':
				focusPoint.x += dad.getMidpoint().x + dad.cameraPosition[0] + 150;
				focusPoint.y += dad.getMidpoint().y + dad.cameraPosition[1] - 100;
				if(stageJson.camera_opponent != null && stageJson.camera_opponent.length > 1)
				{
					focusPoint.x += stageJson.camera_opponent[0];
					focusPoint.y += stageJson.camera_opponent[1];
				}
			case 'gf':
				if(gf.visible) {
					focusPoint.x += gf.getMidpoint().x + gf.cameraPosition[0];
					focusPoint.y += gf.getMidpoint().y + gf.cameraPosition[1];
				}

				if(stageJson.camera_girlfriend != null && stageJson.camera_girlfriend.length > 1)
				{
					focusPoint.x += stageJson.camera_girlfriend[0];
					focusPoint.y += stageJson.camera_girlfriend[1];
				}
		}
		return focusPoint;
	}

	function repositionGirlfriend()
	{
		gf.setPosition(stageJson.girlfriend[0], stageJson.girlfriend[1]);
		gf.x += gf.positionArray[0];
		gf.y += gf.positionArray[1];
	}
	function repositionDad()
	{
		dad.setPosition(stageJson.opponent[0], stageJson.opponent[1]);
		dad.x += dad.positionArray[0];
		dad.y += dad.positionArray[1];
	}
	function repositionBoyfriend()
	{
		boyfriend.setPosition(stageJson.boyfriend[0], stageJson.boyfriend[1]);
		boyfriend.x += boyfriend.positionArray[0];
		boyfriend.y += boyfriend.positionArray[1];
	}

	public function drawDebugOnCamera(spr:FlxSprite):Void
	{
		if (spr == null || !spr.isOnScreen(FlxG.camera))
			return;

		var lineSize:Int = Std.int(Math.max(2, Math.floor(3 / FlxG.camera.zoom)));

		var sprX:Float = spr.x - spr.offset.x;
		var sprY:Float = spr.y - spr.offset.y;
		var sprWidth:Int = Std.int(spr.frameWidth * spr.scale.x);
		var sprHeight:Int = Std.int(spr.frameHeight * spr.scale.y);
		for (num => sel in selectionSprites.members)
		{
			sel.x = sprX;
			sel.y = sprY;
			switch(num)
			{
				case 0: //Top
					sel.setGraphicSize(sprWidth, lineSize);
				case 1: //Bottom
					sel.setGraphicSize(sprWidth, lineSize);
					sel.y += sprHeight - lineSize;
				case 2: //Left
					sel.setGraphicSize(lineSize, sprHeight);
				case 3: //Right
					sel.setGraphicSize(lineSize, sprHeight);
					sel.x += sprWidth - lineSize;
			}
			sel.updateHitbox();
			sel.scrollFactor.set(spr.scrollFactor.x, spr.scrollFactor.y);
		}
		selectionSprites.draw();
	}

	function saveData()
	{
		if(_file != null) return;

		for (field in ['objects', '_editorMeta', 'preload', 'stageUI'])
			Reflect.deleteField(stageJson, field);

		var data = haxe.Json.stringify(stageJson, '\t');
		#if mobile
		unsavedProgress = false;
		StorageUtil.saveContent('$lastLoadedStage.json', data);
		#else
		if (data.length > 0)
		{
			_file = new FileReference();
			_file.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
			_file.addEventListener(Event.CANCEL, onSaveCancel);
			_file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_file.save(data, '$lastLoadedStage.json');
		}
		#end
	}

	var _file:FileReference;
	function onSaveComplete(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		unsavedProgress = false;
		FlxG.log.notice('Successfully saved file.');
	}

	function onSaveCancel(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	function onSaveError(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		FlxG.log.error('Problem saving file');
	}

	override function destroy()
	{
		setTypingKeys(false);
		super.destroy();
	}
}
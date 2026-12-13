package funkin.states.editors;

import funkin.data.backend.StageData;
import funkin.data.objects.Character;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.transition.FlxTransitionableState;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUIButton;
import flixel.addons.ui.FlxUICheckBox;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUIInputText;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUITabMenu;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.util.FlxDestroyUtil;

import openfl.utils.Assets as OpenFlAssets;
import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import flash.net.FileFilter;

import funkin.states.TitleState;

#if sys
import sys.FileSystem;
import sys.io.File;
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
	var spriteList_box:FlxUITabMenu;
	var stageSprites:Array<StageEditorMetaSprite> = [];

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
	var outputTxt:FlxText;

	var animationEditor:StageEditorAnimationSubstate;
	var unsavedProgress:Bool = false;
	var exitConfirmTime:Float = 0;
	var ignoreEvents:Bool = false;

	var inputTexts:Array<FlxUIInputText> = [];
	var dropDowns:Array<FlxUIDropDownMenu> = [];

	var selectionSprites:FlxSpriteGroup = new FlxSpriteGroup();

	inline function mobileOn():Bool
		return #if mobile controls.mobileC #else false #end;

	public static function isReserved(type:String):Bool
		return StageEditorMetaSprite.reservedNames.contains(type);

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		camGame = new FlxCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.reset(camGame);
		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.setDefaultDrawTarget(camGame, true);

		#if DISCORD_ALLOWED
		DiscordClient.changePresence('Stage Editor', 'Stage: ' + lastLoadedStage);
		#end

		if(stageJson == null) stageJson = StageData.getStageFile(lastLoadedStage);
		if(stageJson == null) stageJson = StageData.dummy();
		FlxG.camera.follow(null, LOCKON, 0);

		loadJsonAssetDirectory();
		gf = new Character(0, 0, metaCharName('gf', 'gf'));
		gf.visible = !(stageJson.hide_girlfriend);
		gf.scrollFactor.set(0.95, 0.95);
		dad = new Character(0, 0, metaCharName('dad', 'dad'));
		boyfriend = new Character(0, 0, metaCharName('boyfriend', 'bf'), true);

		for (i in 0...4)
		{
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
		spriteCreatePopup();
		editorUI();

		add(camFollow);
		updateSpriteList();

		addHelpScreen();
		applyHudCameras();
		FlxG.mouse.visible = true;
		animationEditor = new StageEditorAnimationSubstate(camHUD);

		#if mobile
		addTouchPad('LEFT_FULL', 'CHARACTER_EDITOR');
		addTouchPadCamera();
		#end

		super.create();
	}

	function applyHudCameras()
	{
		for (basic in members)
			if(basic != null && basic != camFollow)
				basic.cameras = [camHUD];
	}

	function openPopup(popup:FlxSpriteGroup)
	{
		popup.cameras = [camHUD];
		popup.visible = popup.active = true;
	}

	function getEditorMeta():Dynamic
		return Reflect.field(stageJson, '_editorMeta');

	function metaCharName(which:String, def:String):String
	{
		var meta:Dynamic = getEditorMeta();
		if(meta != null)
		{
			var name:String = Reflect.field(meta, which);
			if(name != null && name.length > 0) return name;
		}
		return def;
	}

	function setMetaCharName(which:String, name:String)
	{
		var meta:Dynamic = getEditorMeta();
		if(meta == null)
		{
			meta = {dad: dad.curCharacter, gf: gf.curCharacter, boyfriend: boyfriend.curCharacter};
			Reflect.setField(stageJson, '_editorMeta', meta);
		}
		Reflect.setField(meta, which, name);
	}

	function charByName(name:String):Character
	{
		return switch(name)
		{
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
			"V/D - Select Previous/Next Sprite",
			"Arrow Buttons/Drag - Move Object",
			"",
			"S - Toggle HUD",
			"G + S - Toggle Selection Rectangle",
			"Hold C - Move Objects and Camera 4x faster"
		] : ["E/Q - Camera Zoom In/Out",
			"J/K/L/I - Move Camera",
			"R - Reset Camera Zoom",
			"W/S - Select Previous/Next Sprite",
			"Arrow Keys/Mouse & Right Click - Move Object",
			"",
			'$btn - Toggle HUD',
			"F12 - Toggle Selection Rectangle",
			"Hold Shift - Move Objects and Camera 4x faster",
			"Hold Control - Move Objects pixel-by-pixel and Camera 4x slower"
		];

		helpBg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		helpBg.scale.set(FlxG.width, FlxG.height);
		helpBg.updateHitbox();
		helpBg.alpha = 0.6;
		helpBg.cameras = [camHUD];
		helpBg.active = helpBg.visible = false;
		add(helpBg);

		helpTexts = new FlxSpriteGroup();
		helpTexts.cameras = [camHUD];
		for (i => txt in str)
		{
			if(txt.length < 1) continue;

			var helpText:FlxText = new FlxText(0, 0, 680, txt, 16);
			helpText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
			helpText.borderColor = FlxColor.BLACK;
			helpText.scrollFactor.set();
			helpText.borderSize = 1;
			helpText.screenCenter();
			add(helpText);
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

	function updateSpriteList()
	{
		for (spr in stageSprites)
			if(spr != null && !isReserved(spr.type))
				spr.sprite = FlxDestroyUtil.destroy(spr.sprite);

		stageSprites = [];
		var hasCharacter:Map<String, Bool> = [];
		var objects:Array<Dynamic> = Reflect.field(stageJson, 'objects');
		if(objects != null)
		{
			for (obj in objects)
			{
				if(obj == null || obj.type == null) continue;

				var type:String = obj.type;
				if(isReserved(type))
				{
					if(hasCharacter.exists(type)) continue;
					hasCharacter.set(type, true);
				}

				var meta:StageEditorMetaSprite = StageEditorMetaSprite.fromJson(obj, gf, dad, boyfriend);
				if(meta != null) stageSprites.push(meta);
			}
		}

		for (character in ['gf', 'dad', 'boyfriend'])
			if(!hasCharacter.exists(character))
				stageSprites.push(new StageEditorMetaSprite({type: character}, charByName(character)));

		listSelected = -1;
		listScroll = 0;
		refreshSpriteList();
	}

	var focusButtons:Array<FlxUIButton> = [];
	var focusTargets:Array<String> = ['dad', 'boyfriend', 'gf'];
	var focusIndex:Int = -1;

	var viewLowCheckbox:FlxUICheckBox;
	var viewHighCheckbox:FlxUICheckBox;

	final listRows:Int = 10;
	final listRowHeight:Int = 20;
	final listWidth:Int = 150;
	var listSelected:Int = -1;
	var listScroll:Int = 0;
	var spriteListGroup:FlxGroup;
	var listTexts:Array<FlxText> = [];
	var listHighlight:FlxSprite;
	var _mousePoint:FlxPoint = FlxPoint.get();

	function screenUI()
	{
		function visibilityFilterUpdate()
		{
			curFilters = 0;
			if(viewLowCheckbox.checked) curFilters |= StageEditorMetaSprite.LOW_QUALITY;
			if(viewHighCheckbox.checked) curFilters |= StageEditorMetaSprite.HIGH_QUALITY;
		}

		spriteList_box = new FlxUITabMenu(null, [{name: 'Sprite List', label: 'Sprite List'}], true);
		spriteList_box.resize(260, 250);
		spriteList_box.x = 25;
		spriteList_box.y = 40;
		spriteList_box.scrollFactor.set();
		spriteList_box.cameras = [camHUD];
		add(spriteList_box);
		addSpriteListBox();

		var bg:FlxSprite = new FlxSprite(0, FlxG.height - 60).makeGraphic(1, 1, FlxColor.BLACK);
		bg.cameras = [camHUD];
		bg.alpha = 0.4;
		bg.scale.set(FlxG.width, FlxG.height - bg.y);
		bg.updateHitbox();
		add(bg);

		var tipText:FlxText = new FlxText(0, FlxG.height - 44, 300, 'Press ${(mobileOn()) ? 'F' : 'F1'} for Help', 20);
		tipText.alignment = CENTER;
		tipText.cameras = [camHUD];
		tipText.scrollFactor.set();
		tipText.screenCenter(X);
		tipText.active = false;
		add(tipText);

		var targetTxt:FlxText = new FlxText(30, FlxG.height - 56, 300, 'Camera Target', 16);
		targetTxt.cameras = [camHUD];
		targetTxt.scrollFactor.set();
		targetTxt.active = false;
		add(targetTxt);

		var names:Array<String> = ['Opponent', 'Boyfriend', 'Girlfriend'];
		for (i in 0...focusTargets.length)
		{
			var idx:Int = i;
			var btn:FlxUIButton = makeButton(30 + (95 * i), FlxG.height - 32, names[i], 90, function() setFocus(idx));
			btn.cameras = [camHUD];
			btn.scrollFactor.set();
			add(btn);
			focusButtons.push(btn);
		}

		viewLowCheckbox = new FlxUICheckBox(FlxG.width - 300, FlxG.height - 40, null, null, 'Show Low Quality Sprites', 120);
		viewLowCheckbox.cameras = [camHUD];
		viewLowCheckbox.callback = visibilityFilterUpdate;
		viewLowCheckbox.checked = false;
		add(viewLowCheckbox);

		viewHighCheckbox = new FlxUICheckBox(FlxG.width - 160, FlxG.height - 40, null, null, 'Show High Quality Sprites', 120);
		viewHighCheckbox.cameras = [camHUD];
		viewHighCheckbox.callback = visibilityFilterUpdate;
		viewHighCheckbox.checked = true;
		add(viewHighCheckbox);
		visibilityFilterUpdate();

		posTxt = new FlxText(0, 50, 500, 'X: 0\nY: 0', 24);
		posTxt.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		posTxt.borderSize = 2;
		posTxt.cameras = [camHUD];
		posTxt.screenCenter(X);
		posTxt.visible = false;
		add(posTxt);

		outputTxt = new FlxText(0, 0, 800, '', 24);
		outputTxt.alignment = CENTER;
		outputTxt.borderStyle = OUTLINE_FAST;
		outputTxt.borderSize = 1;
		outputTxt.cameras = [camHUD];
		outputTxt.screenCenter();
		outputTxt.alpha = 0;
		add(outputTxt);
	}

	function setFocus(index:Int)
	{
		focusIndex = index;
		for (i in 0...focusButtons.length)
			focusButtons[i].color = (i == index) ? FlxColor.LIME : FlxColor.WHITE;

		if(index > -1)
		{
			var point = focusOnTarget(focusTargets[index]);
			camFollow.setPosition(point.x, point.y);
			FlxG.camera.target = camFollow;
		}
		else FlxG.camera.target = null;
	}

	function addSpriteListBox()
	{
		var tab_group = new FlxUI(null, spriteList_box);
		tab_group.name = 'Sprite List';

		spriteListGroup = new FlxGroup();
		var listX:Float = spriteList_box.x + 8;
		var listY:Float = spriteList_box.y + 22;

		listHighlight = new FlxSprite(listX - 2, listY).makeGraphic(1, 1, FlxColor.WHITE);
		listHighlight.alpha = 0.25;
		listHighlight.scale.set(listWidth + 4, listRowHeight);
		listHighlight.updateHitbox();
		listHighlight.cameras = [camHUD];
		listHighlight.scrollFactor.set();
		listHighlight.visible = false;
		spriteListGroup.add(listHighlight);

		for (i in 0...listRows)
		{
			var txt:FlxText = new FlxText(listX, listY + (i * listRowHeight) + 2, listWidth, '', 12);
			txt.cameras = [camHUD];
			txt.scrollFactor.set();
			txt.active = false;
			spriteListGroup.add(txt);
			listTexts.push(txt);
		}

		var buttonX:Float = 175;
		var buttonY:Float = 12;

		var buttonMoveUp:FlxUIButton = makeButton(buttonX, buttonY, 'Move Up', 75, function()
		{
			var spr = getSelected(false);
			if(spr == null) return;

			var idx:Int = stageSprites.indexOf(spr);
			var newIdx:Int = Std.int(Math.min(stageSprites.length - 1, idx + 1));
			stageSprites.remove(spr);
			stageSprites.insert(newIdx, spr);
			unsavedProgress = true;
			selectMeta(spr);
		});
		tab_group.add(buttonMoveUp);

		var buttonMoveDown:FlxUIButton = makeButton(buttonX, buttonY + 30, 'Move Down', 75, function()
		{
			var spr = getSelected(false);
			if(spr == null) return;

			var idx:Int = stageSprites.indexOf(spr);
			var newIdx:Int = Std.int(Math.max(0, idx - 1));
			stageSprites.remove(spr);
			stageSprites.insert(newIdx, spr);
			unsavedProgress = true;
			selectMeta(spr);
		});
		tab_group.add(buttonMoveDown);

		var buttonCreate:FlxUIButton = makeButton(buttonX, buttonY + 60, 'New', 75, function() openPopup(createPopup), FlxColor.GREEN, FlxColor.WHITE);
		tab_group.add(buttonCreate);

		var buttonDuplicate:FlxUIButton = makeButton(buttonX, buttonY + 90, 'Duplicate', 75, function()
		{
			var spr = getSelected();
			if(spr == null) return;

			var copy:StageEditorMetaSprite = spr.clone();
			if(copy == null) return;

			copy.name = findUnoccupiedName('${spr.name}_copy');
			insertMeta(copy, 1);
		}, FlxColor.BLUE, FlxColor.WHITE);
		tab_group.add(buttonDuplicate);

		var buttonDelete:FlxUIButton = makeButton(buttonX, buttonY + 120, 'Delete', 75, function()
		{
			var spr = getSelected();
			if(spr == null) return;

			stageSprites.remove(spr);
			spr.sprite = FlxDestroyUtil.destroy(spr.sprite);
			unsavedProgress = true;

			if(listSelected >= stageSprites.length) listSelected = stageSprites.length - 1;
			refreshSpriteList();
			updateSelectedUI();
		}, FlxColor.RED, FlxColor.WHITE);
		tab_group.add(buttonDelete);

		spriteList_box.addGroup(tab_group);
		spriteList_box.cameras = [camHUD];
		add(spriteListGroup);
	}

	public static function makeButton(x:Float, y:Float, label:String, width:Int, onClick:Void->Void, ?color:FlxColor, ?textColor:FlxColor):FlxUIButton
	{
		var btn:FlxUIButton = new FlxUIButton(x, y, label, onClick);
		btn.resize(width, 20);
		if(color != null)
		{
			btn.color = color;
			btn.label.color = (textColor != null) ? textColor : FlxColor.WHITE;
		}
		return btn;
	}

	function displayName(meta:StageEditorMetaSprite):String
	{
		return switch(meta.type)
		{
			case 'gf': '- Girlfriend -';
			case 'boyfriend': '- Boyfriend -';
			case 'dad': '- Opponent -';
			default: meta.name;
		}
	}

	inline function metaAtList(index:Int):StageEditorMetaSprite
		return stageSprites[stageSprites.length - 1 - index];

	function selectMeta(meta:StageEditorMetaSprite)
	{
		var idx:Int = stageSprites.indexOf(meta);
		listSelected = (idx < 0) ? -1 : (stageSprites.length - 1 - idx);
		refreshSpriteList();
		updateSelectedUI();
	}

	function refreshSpriteList()
	{
		var count:Int = stageSprites.length;
		listSelected = Std.int(Math.max(-1, Math.min(count - 1, listSelected)));

		if(listSelected > -1)
		{
			if(listSelected < listScroll) listScroll = listSelected;
			else if(listSelected >= listScroll + listRows) listScroll = listSelected - listRows + 1;
		}
		listScroll = Std.int(Math.max(0, Math.min(count - listRows, listScroll)));

		listHighlight.visible = false;
		for (i in 0...listRows)
		{
			var idx:Int = listScroll + i;
			var txt:FlxText = listTexts[i];
			if(idx < count)
			{
				txt.visible = true;
				txt.text = displayName(metaAtList(idx));
				txt.color = (idx == listSelected) ? FlxColor.LIME : FlxColor.WHITE;
				if(idx == listSelected)
				{
					listHighlight.visible = true;
					listHighlight.y = spriteList_box.y + 22 + (i * listRowHeight);
				}
			}
			else txt.visible = false;
		}
	}

	function updateListMouse()
	{
		if(!spriteListGroup.active || createPopup.visible || copyPopup.visible) return;

		FlxG.mouse.getScreenPosition(camHUD, _mousePoint);
		var listX:Float = spriteList_box.x + 8;
		var listY:Float = spriteList_box.y + 22;
		var overList:Bool = (_mousePoint.x >= listX && _mousePoint.x <= listX + listWidth &&
			_mousePoint.y >= listY && _mousePoint.y < listY + (listRows * listRowHeight));

		if(overList)
		{
			if(FlxG.mouse.wheel != 0)
			{
				listScroll -= FlxG.mouse.wheel;
				refreshSpriteList();
			}

			if(FlxG.mouse.justPressed)
			{
				var row:Int = Math.floor((_mousePoint.y - listY) / listRowHeight);
				var idx:Int = listScroll + row;
				if(idx < stageSprites.length)
				{
					listSelected = idx;
					refreshSpriteList();
					updateSelectedUI();
				}
			}
		}
	}

	function showOutput(txt:String, isError:Bool = false)
	{
		outputTxt.color = isError ? FlxColor.RED : FlxColor.WHITE;
		outputTxt.text = txt;
		outputTime = 3;

		if(isError) FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
		else FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}

	var createPopup:FlxSpriteGroup;
	var copyPopup:FlxSpriteGroup;
	var copyPopupTxt:FlxText;
	var pendingCopyPath:String = null;

	function findUnoccupiedName(prefix = 'sprite')
	{
		var num:Int = 1;
		var name:String = 'unnamed';
		while(true)
		{
			var cantUseName:Bool = false;

			name = prefix + num;
			for (basic in stageSprites)
			{
				if(basic.name == name)
				{
					cantUseName = true;
					break;
				}
			}

			if(cantUseName)
			{
				num++;
				continue;
			}
			break;
		}
		return name;
	}

	function insertMeta(meta:StageEditorMetaSprite, insertOffset:Int = 0)
	{
		var num:Int = Std.int(Math.max(0, Math.min(stageSprites.length, stageSprites.length - listSelected - 1 + insertOffset)));
		stageSprites.insert(num, meta);
		createPopup.visible = createPopup.active = false;
		selectMeta(meta);
		unsavedProgress = true;
	}

	function spriteCreatePopup()
	{
		createPopup = new FlxSpriteGroup();
		createPopup.cameras = [camHUD];

		var bg:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		bg.alpha = 0.8;
		bg.scale.set(300, 240);
		bg.updateHitbox();
		bg.screenCenter();
		createPopup.add(bg);

		var txt:FlxText = new FlxText(0, bg.y + 10, 180, 'New Sprite', 24);
		txt.screenCenter(X);
		txt.alignment = CENTER;
		createPopup.add(txt);

		var btnY = 320;
		var btn:FlxUIButton = makeButton(0, btnY, 'No Animation', 120, function() loadImage('sprite'));
		btn.screenCenter(X);
		createPopup.add(btn);

		btnY += 50;
		var btn:FlxUIButton = makeButton(0, btnY, 'Animated', 120, function() loadImage('animatedSprite'));
		btn.screenCenter(X);
		createPopup.add(btn);

		btnY += 50;
		var btn:FlxUIButton = makeButton(0, btnY, 'Solid Color', 120, function() {
			var spr:StageEditorSprite = new StageEditorSprite();
			spr.makeGraphic(1, 1, FlxColor.WHITE);
			var meta:StageEditorMetaSprite = new StageEditorMetaSprite({type: 'square', scale: [200, 200], name: findUnoccupiedName()}, spr);
			spr.screenCenter();
			insertMeta(meta);
		});
		btn.screenCenter(X);
		createPopup.add(btn);
		add(createPopup);
		createPopup.visible = createPopup.active = false;

		copyPopup = new FlxSpriteGroup();
		copyPopup.cameras = [camHUD];

		var cbg:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		cbg.alpha = 0.9;
		cbg.scale.set(480, 160);
		cbg.updateHitbox();
		cbg.screenCenter();
		copyPopup.add(cbg);

		var ctitle:FlxText = new FlxText(0, cbg.y + 12, 460, 'This file is not inside Psych Engine.', 16);
		ctitle.alignment = CENTER;
		ctitle.screenCenter(X);
		copyPopup.add(ctitle);

		copyPopupTxt = new FlxText(0, cbg.y + 60, 460, '', 11);
		copyPopupTxt.alignment = CENTER;
		copyPopupTxt.screenCenter(X);
		copyPopup.add(copyPopupTxt);

		var okBtn:FlxUIButton = makeButton(0, cbg.y + 115, 'OK', 80, function() confirmCopyImage(), FlxColor.GREEN, FlxColor.WHITE);
		okBtn.screenCenter(X);
		okBtn.x -= 60;
		copyPopup.add(okBtn);

		var cancelBtn:FlxUIButton = makeButton(0, cbg.y + 115, 'Cancel', 80, function() {
			_makeNewSprite = null;
			pendingCopyPath = null;
			copyPopup.visible = copyPopup.active = false;
		});
		cancelBtn.screenCenter(X);
		cancelBtn.x += 60;
		copyPopup.add(cancelBtn);

		add(copyPopup);
		copyPopup.visible = copyPopup.active = false;
	}

	function editorUI()
	{
		var tabs = [
			{name: 'Meta', label: 'Meta'},
			{name: 'Data', label: 'Data'},
			{name: 'Object', label: 'Object'}
		];

		UI_stagebox = new FlxUITabMenu(null, [{name: 'Stage', label: 'Stage'}], true);
		UI_stagebox.resize(250, 100);
		UI_stagebox.x = FlxG.width - 275;
		UI_stagebox.y = 25;
		UI_stagebox.scrollFactor.set();
		UI_stagebox.cameras = [camHUD];

		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.resize(250, 400);
		UI_box.x = FlxG.width - 275;
		UI_box.y = UI_stagebox.y + UI_stagebox.height + 30;
		UI_box.scrollFactor.set();
		UI_box.cameras = [camHUD];

		add(UI_box);
		add(UI_stagebox);

		addDataTab();
		addObjectTab();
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
			saveObjectsToJson();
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
		if(focusIndex > -1)
		{
			var point = focusOnTarget(focusTargets[focusIndex]);
			camFollow.setPosition(point.x, point.y);
		}
	}

	var colorInputText:FlxUIInputText;
	var nameInputText:FlxUIInputText;
	var imgTxt:FlxText;

	var scaleStepperX:FlxUINumericStepper;
	var scaleStepperY:FlxUINumericStepper;
	var scrollStepperX:FlxUINumericStepper;
	var scrollStepperY:FlxUINumericStepper;
	var angleStepper:FlxUINumericStepper;
	var alphaStepper:FlxUINumericStepper;

	var antialiasingCheckbox:FlxUICheckBox;
	var flipXCheckBox:FlxUICheckBox;
	var flipYCheckBox:FlxUICheckBox;
	var lowQualityCheckbox:FlxUICheckBox;
	var highQualityCheckbox:FlxUICheckBox;

	function getSelected(blockReserved:Bool = true):StageEditorMetaSprite
	{
		if(listSelected >= 0 && listSelected < stageSprites.length)
		{
			var spr = metaAtList(listSelected);
			if(spr != null && (!blockReserved || !isReserved(spr.type)))
				return spr;
		}
		return null;
	}

	function addObjectTab()
	{
		var tab_group = new FlxUI(null, UI_box);
		tab_group.name = 'Object';

		var objX = 10;
		tab_group.add(new FlxText(objX, 12, 200, 'Name (for Lua/HScript):'));
		nameInputText = new FlxUIInputText(objX, 30, 140, '', 8);
		inputTexts.push(nameInputText);

		imgTxt = new FlxText(objX, 50, 230, 'Image: ', 8);
		var imgButton:FlxUIButton = makeButton(objX, 65, 'Change Image', 95, function() {
			trace('attempt to load image');
			loadImage();
		});

		var animationsButton:FlxUIButton = makeButton(objX + 110, 65, 'Animations', 95, function() {
			var selected = getSelected();
			if(selected == null)
				return;

			if(selected.type != 'animatedSprite')
			{
				showOutput('Only Animated Sprites can hold Animation data.', true);
				return;
			}

			destroySubStates = false;
			persistentDraw = false;
			animationEditor.target = selected;
			unsavedProgress = true;
			openSubState(animationEditor);
		});

		tab_group.add(new FlxText(objX, 92, 80, 'Color:'));
		colorInputText = new FlxUIInputText(objX, 110, 80, 'FFFFFF', 8);
		inputTexts.push(colorInputText);

		tab_group.add(new FlxText(objX, 137, 100, 'Scale (X/Y):'));
		scaleStepperX = new FlxUINumericStepper(objX, 155, 0.05, 1, 0.05, 10, 2);
		scaleStepperY = new FlxUINumericStepper(objX + 100, 155, 0.05, 1, 0.05, 10, 2);

		tab_group.add(new FlxText(objX, 177, 150, 'Scroll Factor (X/Y):'));
		scrollStepperX = new FlxUINumericStepper(objX, 195, 0.05, 1, 0, 10, 2);
		scrollStepperY = new FlxUINumericStepper(objX + 100, 195, 0.05, 1, 0, 10, 2);

		tab_group.add(new FlxText(objX, 217, 80, 'Opacity:'));
		alphaStepper = new FlxUINumericStepper(objX, 235, 0.1, 1, 0, 1, 2);

		antialiasingCheckbox = new FlxUICheckBox(objX + 110, 235, null, null, 'Anti-Aliasing', 90);
		antialiasingCheckbox.callback = function()
		{
			unsavedProgress = true;
			var selected = getSelected();
			if(selected != null)
			{
				if(selected.type != 'square')
					selected.antialiasing = antialiasingCheckbox.checked;
				else
				{
					antialiasingCheckbox.checked = false;
					selected.antialiasing = false;
				}
			}
		};

		tab_group.add(new FlxText(objX, 257, 80, 'Angle:'));
		angleStepper = new FlxUINumericStepper(objX, 275, 10, 0, 0, 360, 0);

		function updateFlip()
		{
			unsavedProgress = true;
			var selected = getSelected();
			if(selected != null)
			{
				if(selected.type != 'square')
				{
					selected.flipX = flipXCheckBox.checked;
					selected.flipY = flipYCheckBox.checked;
				}
				else
				{
					flipXCheckBox.checked = flipYCheckBox.checked = false;
					selected.flipX = selected.flipY = false;
				}
			}
		}

		flipXCheckBox = new FlxUICheckBox(objX, 300, null, null, 'Flip X', 60);
		flipXCheckBox.callback = updateFlip;
		flipYCheckBox = new FlxUICheckBox(objX + 100, 300, null, null, 'Flip Y', 60);
		flipYCheckBox.callback = updateFlip;

		function recalcFilter()
		{
			unsavedProgress = true;
			var selected = getSelected();
			if(selected != null)
			{
				var filt:Int = 0;
				if(lowQualityCheckbox.checked) filt |= StageEditorMetaSprite.LOW_QUALITY;
				if(highQualityCheckbox.checked) filt |= StageEditorMetaSprite.HIGH_QUALITY;
				selected.filters = filt;
			}
		};
		tab_group.add(new FlxText(objX, 322, 100, 'Visible in:'));
		lowQualityCheckbox = new FlxUICheckBox(objX, 340, null, null, 'Low Quality', 80);
		highQualityCheckbox = new FlxUICheckBox(objX + 100, 340, null, null, 'High Quality', 80);
		lowQualityCheckbox.callback = recalcFilter;
		highQualityCheckbox.callback = recalcFilter;

		tab_group.add(nameInputText);
		tab_group.add(imgTxt);
		tab_group.add(imgButton);
		tab_group.add(animationsButton);
		tab_group.add(colorInputText);
		tab_group.add(scaleStepperX);
		tab_group.add(scaleStepperY);
		tab_group.add(scrollStepperX);
		tab_group.add(scrollStepperY);
		tab_group.add(alphaStepper);
		tab_group.add(antialiasingCheckbox);
		tab_group.add(angleStepper);
		tab_group.add(flipXCheckBox);
		tab_group.add(flipYCheckBox);
		tab_group.add(lowQualityCheckbox);
		tab_group.add(highQualityCheckbox);

		UI_box.addGroup(tab_group);
	}

	function onNameChanged()
	{
		var selected = getSelected();
		if(selected == null) return;

		var changedName:String = nameInputText.text;
		var clean:String = ~/[^a-zA-Z0-9_\-]/g.replace(changedName, '');
		if(clean != changedName)
		{
			ignoreEvents = true;
			nameInputText.text = changedName = clean;
			ignoreEvents = false;
		}

		if(changedName.length < 1)
		{
			showOutput('Sprite name cannot be empty!', true);
			return;
		}

		if(isReserved(changedName))
		{
			showOutput('To avoid conflicts, this name cannot be used!', true);
			return;
		}

		for (basic in stageSprites)
		{
			if (selected != basic && basic.name == changedName)
			{
				showOutput('Name "$changedName" is already in use!', true);
				return;
			}
		}

		selected.name = changedName;
		refreshSpriteList();
		outputTime = 0;
		outputTxt.alpha = 0;
	}

	function onColorChanged()
	{
		var text:String = colorInputText.text;
		var clean:String = ~/[^a-zA-Z0-9]/g.replace(text, '');
		if(clean != text)
		{
			ignoreEvents = true;
			colorInputText.text = clean;
			ignoreEvents = false;
		}

		var selected = getSelected();
		if(selected != null)
			selected.color = clean;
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

				unsavedProgress = true;
				swapCharacter(which, selected);
				setMetaCharName(which, selected);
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

		switch(which)
		{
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

		for (meta in stageSprites)
			if(meta != null && meta.type == which)
				meta.sprite = fresh;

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
			updateSpriteList();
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
			updateSpriteList();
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
				updateSpriteList();
				updateStageDataUI();
				reloadCharacters();
				reloadStageDropDown();
			}
			else
			{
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

		//checkboxes
		hideGirlfriendCheckbox.checked = (stageJson.hide_girlfriend);
		gf.visible = !hideGirlfriendCheckbox.checked;
		//steppers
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

	function updateSelectedUI()
	{
		posTxt.visible = false;
		var selected = getSelected(false);
		if(selected == null) return;

		var displayX:Float = Math.round(selected.x);
		var displayY:Float = Math.round(selected.y);

		var char:Character = selected.character;
		if(char != null)
		{
			displayX -= char.positionArray[0];
			displayY -= char.positionArray[1];
		}

		posTxt.text = 'X: $displayX\nY: $displayY';
		posTxt.visible = true;

		var selected = getSelected();
		if(selected == null) return;

		ignoreEvents = true;

		// Texts/Input Texts
		colorInputText.text = selected.color;
		nameInputText.text = selected.name;
		imgTxt.text = 'Image: ' + selected.image;

		// Steppers
		if (selected.type != 'square')
		{
			scaleStepperX.decimals = scaleStepperY.decimals = 2;
			scaleStepperX.max = scaleStepperY.max = 10;
			scaleStepperX.min = scaleStepperY.min = 0.05;
			scaleStepperX.stepSize = scaleStepperY.stepSize = 0.05;
		}
		else
		{
			scaleStepperX.decimals = scaleStepperY.decimals = 0;
			scaleStepperX.max = scaleStepperY.max = 10000;
			scaleStepperX.min = scaleStepperY.min = 50;
			scaleStepperX.stepSize = scaleStepperY.stepSize = 50;
		}
		scaleStepperX.value = selected.scale[0];
		scaleStepperY.value = selected.scale[1];
		scrollStepperX.value = selected.scroll[0];
		scrollStepperY.value = selected.scroll[1];
		angleStepper.value = selected.angle;
		alphaStepper.value = selected.alpha;

		// Checkboxes
		antialiasingCheckbox.checked = selected.antialiasing;
		flipXCheckBox.checked = selected.flipX;
		flipYCheckBox.checked = selected.flipY;
		lowQualityCheckbox.checked = (selected.filters & StageEditorMetaSprite.LOW_QUALITY) == StageEditorMetaSprite.LOW_QUALITY;
		highQualityCheckbox.checked = (selected.filters & StageEditorMetaSprite.HIGH_QUALITY) == StageEditorMetaSprite.HIGH_QUALITY;

		ignoreEvents = false;
	}

	function reloadCharacters()
	{
		var meta:Dynamic = getEditorMeta();
		if(meta != null)
		{
			for (which in ['gf', 'dad', 'boyfriend'])
			{
				var name:String = Reflect.field(meta, which);
				if(name != null && name.length > 0 && charByName(which).curCharacter != name)
					swapCharacter(which, name);
			}
		}
		gf.visible = !(stageJson.hide_girlfriend);
		repositionGirlfriend();
		repositionDad();
		repositionBoyfriend();

		setFocus(-1);
		var point = focusOnTarget('boyfriend');
		FlxG.camera.scroll.set(point.x - FlxG.width/2, point.y - FlxG.height/2);
		FlxG.camera.zoom = stageJson.defaultZoom;
		setDropDown(oppDropdown, dad.curCharacter);
		setDropDown(gfDropdown, gf.curCharacter);
		setDropDown(plDropdown, boyfriend.curCharacter);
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

	function checkUIOnObject()
	{
		if(UI_box.selected_tab_id == 'Object' && getSelected() == null)
			UI_box.selected_tab_id = 'Data';
	}

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if(ignoreEvents) return;

		if(id == FlxUIInputText.CHANGE_EVENT && (sender is FlxUIInputText))
		{
			unsavedProgress = true;
			if(sender == nameInputText) onNameChanged();
			else if(sender == colorInputText) onColorChanged();
		}
		else if(id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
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
			else
			{
				var selected = getSelected();
				if(selected != null)
				{
					if(sender == scaleStepperX || sender == scaleStepperY)
						selected.setScale(scaleStepperX.value, scaleStepperY.value);
					else if(sender == scrollStepperX || sender == scrollStepperY)
						selected.setScrollFactor(scrollStepperX.value, scrollStepperY.value);
					else if(sender == alphaStepper)
						selected.alpha = alphaStepper.value;
					else if(sender == angleStepper)
						selected.angle = angleStepper.value;
				}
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
		for (input in inputTexts)
			if(input.hasFocus)
				return true;

		for (stepper in [camDadStepperX, camDadStepperY, camGfStepperX, camGfStepperY, camBfStepperX, camBfStepperY,
			zoomStepper, cameraSpeedStepper, scaleStepperX, scaleStepperY, scrollStepperX, scrollStepperY, alphaStepper, angleStepper])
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
		if(typing)
		{
			FlxG.sound.muteKeys = [];
			FlxG.sound.volumeDownKeys = [];
			FlxG.sound.volumeUpKeys = [];
		}
		else
		{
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

	function moveSelection(dir:Int)
	{
		var count:Int = stageSprites.length;
		if(count < 1) return;

		if(listSelected < 0) listSelected = (dir > 0) ? 0 : count - 1;
		else listSelected = wrapInt(listSelected + dir, 0, count - 1);

		refreshSpriteList();
		checkUIOnObject();
		updateSelectedUI();
	}

	public static function wrapInt(value:Int, min:Int, max:Int):Int
	{
		var range:Int = max - min + 1;
		return min + (((value - min) % range) + range) % range;
	}

	var outputTime:Float = 0;
	override function update(elapsed:Float)
	{
		if(createPopup.visible && (FlxG.mouse.justPressedRight || (FlxG.mouse.justPressed && !FlxG.mouse.overlaps(createPopup, camHUD))))
			createPopup.visible = createPopup.active = false;

		for (basic in stageSprites)
			basic.update(curFilters, elapsed);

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
		if(touchPad != null)
		{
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

		checkUIOnObject();
		updateListMouse();

		if(FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justReleased.BACK #end || tBack)
		{
			if(isDropDownOpen()) return;

			if(helpBg.visible) toggleHelp();
			else if(copyPopup.visible)
			{
				_makeNewSprite = null;
				pendingCopyPath = null;
				copyPopup.visible = copyPopup.active = false;
			}
			else if(createPopup.visible) createPopup.visible = createPopup.active = false;
			else if(!unsavedProgress || exitConfirmTime > 0) exitEditor();
			else
			{
				exitConfirmTime = 3;
				showOutput('You have unsaved changes! Press ESC again to exit.', true);
			}
			return;
		}

		if(isDropDownOpen() || copyPopup.visible) return;

		if(FlxG.keys.justPressed.W || tPrev) moveSelection(-1);
		else if(FlxG.keys.justPressed.S || tNext) moveSelection(1);

		if(FlxG.keys.justPressed.F1 || tHelp)
			toggleHelp();

		if(#if FLX_DEBUG FlxG.keys.justPressed.F3 #else FlxG.keys.justPressed.F2 #end || tHud)
		{
			UI_box.visible = !UI_box.visible;
			UI_box.active = !UI_box.active;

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

			var objs:Array<Dynamic> = [UI_stagebox, spriteListGroup, spriteList_box];
			for (obj in objs)
			{
				obj.visible = UI_box.visible;
				obj.active = UI_box.active;
			}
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

		// SPRITE X/Y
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
			var spr = getSelected(false);
			if(spr != null)
			{
				unsavedProgress = true;
				var displayX:Float, displayY:Float;
				spr.x = displayX = Math.round(spr.x + moveX);
				spr.y = displayY = Math.round(spr.y + moveY);
				var char:Character = spr.character;
				if(char != null)
				{
					switch(spr.type)
					{
						case 'boyfriend':
							stageJson.boyfriend[0] = displayX = spr.x - char.positionArray[0];
							stageJson.boyfriend[1] = displayY = spr.y - char.positionArray[1];
						case 'gf':
							stageJson.girlfriend[0] = displayX = spr.x - char.positionArray[0];
							stageJson.girlfriend[1] = displayY = spr.y - char.positionArray[1];
						case 'dad':
							stageJson.opponent[0] = displayX = spr.x - char.positionArray[0];
							stageJson.opponent[1] = displayY = spr.y - char.positionArray[1];
					}
				}
				posTxt.text = 'X: $displayX\nY: $displayY';
			}
		}
	}

	var curFilters:Int = StageEditorMetaSprite.LOW_QUALITY | StageEditorMetaSprite.HIGH_QUALITY;
	override function draw()
	{
		if(persistentDraw || subState == null)
		{
			for (basic in stageSprites)
				if(basic.visible)
					basic.draw(curFilters);

			if(showSelectionQuad && listSelected > -1)
			{
				var spr = getSelected(false);
				if(spr != null) drawDebugOnCamera(spr.sprite);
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
				if(gf.visible)
				{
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

	function saveObjectsToJson()
	{
		var objects:Array<Dynamic> = [];
		for (basic in stageSprites)
			objects.push(basic.formatToJson());
		Reflect.setField(stageJson, 'objects', objects);
	}

	function saveData()
	{
		if(_file != null) return;

		saveObjectsToJson();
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

	/**
		* Called when the save file dialog is cancelled.
		*/
	function onSaveCancel(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	/**
		* Called if there is an error while saving the stage file.
		*/
	function onSaveError(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		FlxG.log.error('Problem saving file');
	}

	var _makeNewSprite:String = null;
	var pendingModFolder:String = null;
	public function loadImage(onNewSprite:String = null)
	{
		if(_file != null) return;

		_makeNewSprite = onNewSprite;
		_file = new FileReference();
		_file.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onLoadComplete);
		_file.addEventListener(Event.CANCEL, onLoadCancel);
		_file.addEventListener(IOErrorEvent.IO_ERROR, onLoadError);

		final filters = [new FileFilter('PNG (Image)', '*.png'), new FileFilter('XML (Sparrow)', '*.xml'), new FileFilter('TXT (Packer)', '*.txt')];
		_file.browse(#if !mac filters #else [] #end);
	}

	function applyLoadedSprite(imageToLoad:String)
	{
		if(_makeNewSprite != null)
		{
			if(_makeNewSprite == 'animatedSprite' && !Paths.fileExists('images/$imageToLoad.xml', TEXT) &&
				!Paths.fileExists('images/$imageToLoad.txt', TEXT))
			{
				showOutput('No Animation file found with the same name of the image!', true);
				_makeNewSprite = null;
				return;
			}
			insertMeta(new StageEditorMetaSprite({type: _makeNewSprite, name: findUnoccupiedName()}, new StageEditorSprite()));
		}

		var selected = getSelected();
		tryLoadImage(selected, imageToLoad);

		if(_makeNewSprite != null && selected != null)
		{
			selected.sprite.x = Math.round(FlxG.camera.scroll.x + FlxG.width/2 - selected.sprite.width/2);
			selected.sprite.y = Math.round(FlxG.camera.scroll.y + FlxG.height/2 - selected.sprite.height/2);
			posTxt.visible = true;
			posTxt.text = 'X: ${selected.sprite.x}\nY: ${selected.sprite.y}';
		}
		_makeNewSprite = null;
	}

	function confirmCopyImage()
	{
		#if (sys && MODS_ALLOWED)
		var fullPath:String = pendingCopyPath;
		var modFolder:String = pendingModFolder;
		if(fullPath == null || modFolder == null) return;

		var fileName:String = fullPath.substring(fullPath.lastIndexOf('/') + 1, fullPath.lastIndexOf('.'));
		var pathNoExt:String = fullPath.substring(0, fullPath.lastIndexOf('.'));
		function saveFile(ext:String)
		{
			var p1:String = '$pathNoExt.$ext';
			var p2:String = modFolder + '$fileName.$ext';
			trace(p1, p2);
			if(FileSystem.exists(p1))
				File.saveBytes(p2, File.getBytes(p1));
		}

		FileSystem.createDirectory(modFolder);
		saveFile('png');
		saveFile('xml');
		saveFile('txt');

		copyPopup.visible = copyPopup.active = false;
		pendingCopyPath = null;
		applyLoadedSprite(fileName);
		#end
	}

	private function onLoadComplete(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onLoadComplete);
		_file.removeEventListener(Event.CANCEL, onLoadCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onLoadError);

		#if sys
		var fullPath:String = null;
		@:privateAccess
		if(_file.__path != null) fullPath = _file.__path;
		_file = null;

		if(fullPath != null)
		{
			fullPath = fullPath.replace('\\', '/');
			var exePath = Sys.getCwd().replace('\\', '/');
			if(fullPath.startsWith(exePath))
			{
				fullPath = fullPath.substr(exePath.length);
				if((fullPath.startsWith('assets/') #if MODS_ALLOWED || fullPath.startsWith('mods/') #end) && fullPath.contains('/images/'))
				{
					applyLoadedSprite(fullPath.substring(fullPath.indexOf('/images/') + '/images/'.length, fullPath.lastIndexOf('.')));
					//trace('Inside Psych Engine Folder');
					return;
				}
			}

			createPopup.visible = createPopup.active = false;
			#if MODS_ALLOWED
			pendingCopyPath = fullPath;
			pendingModFolder = (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0) ? Paths.mods('${Mods.currentModDirectory}/images/') : Paths.mods('images/');
			copyPopupTxt.text = 'Copy to: "$pendingModFolder"?';
			openPopup(copyPopup);
			#else
			showOutput('ERROR! File cannot be used, move it to "assets" and recompile.', true);
			_makeNewSprite = null;
			#end
		}
		#else
		_file = null;
		trace('File couldn\'t be loaded! You aren\'t on Desktop, are you?');
		#end
	}

	function tryLoadImage(spr:StageEditorMetaSprite, imgPath:String)
	{
		if(spr == null || isReserved(spr.type) || spr.type == 'square' || imgPath == null) return;

		spr.image = imgPath;
		unsavedProgress = true;
		updateSelectedUI();
	}

	/**
		* Called when the load file dialog is cancelled.
		*/
	private function onLoadCancel(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onLoadComplete);
		_file.removeEventListener(Event.CANCEL, onLoadCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_file = null;

		if(_makeNewSprite != null)
		{
			createPopup.visible = createPopup.active = false;
			_makeNewSprite = null;
		}
		trace('Cancelled file loading.');
	}

	/**
		* Called if there is an error while loading the image.
		*/
	private function onLoadError(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onLoadComplete);
		_file.removeEventListener(Event.CANCEL, onLoadCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_file = null;

		if(_makeNewSprite != null)
		{
			createPopup.visible = createPopup.active = false;
			_makeNewSprite = null;
		}
		trace('Problem loading file');
	}

	override function destroy()
	{
		setTypingKeys(false);
		destroySubStates = true;
		animationEditor.destroy();
		_mousePoint.put();
		super.destroy();
	}
}

class StageEditorSprite extends FlxSprite
{
	public var animOffsets:Map<String, Array<Float>> = new Map<String, Array<Float>>();

	public function new(?x:Float = 0, ?y:Float = 0)
	{
		super(x, y);
		antialiasing = ClientPrefs.data.antialiasing;
	}

	public function addOffset(name:String, x:Float = 0, y:Float = 0)
		animOffsets.set(name, [x, y]);

	public function playAnim(name:String, force:Bool = false)
	{
		animation.play(name, force);

		var offsets:Array<Float> = animOffsets.get(name);
		if(offsets != null) offset.set(offsets[0], offsets[1]);
		else updateHitbox();
	}
}

class StageEditorMetaSprite
{
	public static final reservedNames:Array<String> = ['gf', 'dad', 'boyfriend'];
	public static inline var LOW_QUALITY:Int = 1;
	public static inline var HIGH_QUALITY:Int = 2;

	public var sprite:FlxSprite;
	public var visible(get, set):Bool;
	function get_visible() return sprite.visible;
	function set_visible(v:Bool) return (sprite.visible = v);

	public var character(get, never):Character;
	function get_character():Character
		return Std.isOfType(sprite, Character) ? cast sprite : null;

	// basic variables for all types
	public var type:String;

	// variables for all types that aren't Character
	public var name:String;
	public var filters:Int = LOW_QUALITY | HIGH_QUALITY;
	public var x(get, set):Float;
	public var y(get, set):Float;
	public var alpha(get, set):Float;
	public var angle(get, set):Float;
	function get_x() return sprite.x;
	function set_x(v:Float) return (sprite.x = v);
	function get_y() return sprite.y;
	function set_y(v:Float) return (sprite.y = v);
	function get_alpha() return sprite.alpha;
	function set_alpha(v:Float) return (sprite.alpha = v);
	function get_angle() return sprite.angle;
	function set_angle(v:Float) return (sprite.angle = v);

	public var color(default, set):String = 'FFFFFF';
	function set_color(v:String)
	{
		sprite.color = CoolUtil.colorFromString(v);
		return (color = v);
	}
	public var image(default, set):String = 'unknown';
	function set_image(v:String)
	{
		try
		{
			switch(type)
			{
				case 'sprite':
					sprite.loadGraphic(Paths.image(v));
				case 'animatedSprite':
					if(Paths.fileExists('images/$v.txt', TEXT) && !Paths.fileExists('images/$v.xml', TEXT))
						sprite.frames = Paths.getPackerAtlas(v);
					else
						sprite.frames = Paths.getSparrowAtlas(v);
			}
		}
		catch (e:Dynamic) {}
		sprite.updateHitbox();
		image = v;
		rebuildAnimations();
		return v;
	}

	public var scroll:Array<Float> = [1, 1];
	public function setScrollFactor(scrX:Null<Float> = null, scrY:Null<Float> = null)
	{
		scroll[0] = (scrX != null ? scrX : scroll[0]);
		scroll[1] = (scrY != null ? scrY : scroll[1]);
		sprite.scrollFactor.set(scroll[0], scroll[1]);
	}

	public var scale:Array<Float> = [1, 1];
	public var antialiasing(default, set):Bool = true;
	function set_antialiasing(v:Bool)
	{
		sprite.antialiasing = (v && ClientPrefs.data.antialiasing);
		return (antialiasing = v);
	}

	public function setScale(wid:Null<Float> = null, hei:Null<Float> = null)
	{
		scale[0] = (wid != null ? wid : scale[0]);
		scale[1] = (hei != null ? hei : scale[1]);
		sprite.scale.set(scale[0], scale[1]);
		sprite.updateHitbox();
	}

	public var flipX(get, set):Bool;
	public var flipY(get, set):Bool;
	function get_flipX() return sprite.flipX;
	function set_flipX(v:Bool) return (sprite.flipX = (v && type != 'square'));
	function get_flipY() return sprite.flipY;
	function set_flipY(v:Bool) return (sprite.flipY = (v && type != 'square'));

	// "animatedSprite" only variables
	public var firstAnimation:String;
	public var animations:Array<AnimArray>;

	public function new(data:Dynamic, spr:FlxSprite)
	{
		this.sprite = spr;
		if(data == null) return;

		this.type = data.type;
		switch(this.type)
		{
			case 'sprite', 'square', 'animatedSprite':
				if(data.name != null) name = data.name;
				if(type != 'square' && data.image != null) image = data.image;
				if(data.scale != null)
				{
					var sc:Array<Float> = data.scale;
					setScale(sc[0], sc[1]);
				}
				if(data.scroll != null)
				{
					var sr:Array<Float> = data.scroll;
					setScrollFactor(sr[0], sr[1]);
				}
				if(data.color != null) color = data.color;
				if(data.filters != null) filters = data.filters;
				if(data.antialiasing != null) antialiasing = data.antialiasing;

				if(data.x != null) x = data.x;
				if(data.y != null) y = data.y;
				if(data.alpha != null) alpha = data.alpha;
				if(data.angle != null) angle = data.angle;
				if(data.flipX != null) flipX = data.flipX;
				if(data.flipY != null) flipY = data.flipY;

				if(this.type == 'animatedSprite')
				{
					this.animations = data.animations;
					this.firstAnimation = data.firstAnimation;
					rebuildAnimations();
				}
		}
	}

	public static function fromJson(data:Dynamic, gf:FlxSprite, dad:FlxSprite, boyfriend:FlxSprite):StageEditorMetaSprite
	{
		if(data == null || data.type == null) return null;

		var type:String = data.type;
		switch(type)
		{
			case 'gf':
				return new StageEditorMetaSprite({type: 'gf'}, gf);
			case 'dad':
				return new StageEditorMetaSprite({type: 'dad'}, dad);
			case 'boyfriend':
				return new StageEditorMetaSprite({type: 'boyfriend'}, boyfriend);
			case 'sprite', 'animatedSprite', 'square':
				var spr:StageEditorSprite = new StageEditorSprite();
				if(type == 'square') spr.makeGraphic(1, 1, FlxColor.WHITE);
				return new StageEditorMetaSprite(data, spr);
			default:
				return null;
		}
	}

	public function clone():StageEditorMetaSprite
	{
		if(StageEditorMetaSprite.reservedNames.contains(type)) return null;

		var data:Dynamic = haxe.Json.parse(haxe.Json.stringify(formatToJson()));
		return fromJson(data, null, null, null);
	}

	public function rebuildAnimations()
	{
		if(type != 'animatedSprite' || animations == null || !Std.isOfType(sprite, StageEditorSprite)) return;

		var spr:StageEditorSprite = cast sprite;
		spr.animOffsets.clear();
		for (anim in animations)
		{
			if(anim == null || anim.anim == null) continue;

			if(anim.indices != null && anim.indices.length > 0)
				spr.animation.addByIndices(anim.anim, anim.name, anim.indices, '', anim.fps, anim.loop);
			else
				spr.animation.addByPrefix(anim.anim, anim.name, anim.fps, anim.loop);

			if(anim.offsets != null && anim.offsets.length > 1)
				spr.addOffset(anim.anim, anim.offsets[0], anim.offsets[1]);
		}

		var first:String = firstAnimation;
		if(first == null || !spr.animation.exists(first))
			first = (animations.length > 0 && animations[0] != null) ? animations[0].anim : null;

		if(first != null && spr.animation.exists(first))
			spr.playAnim(first, true);
	}

	public function formatToJson()
	{
		var obj:Dynamic = {type: type};
		switch(type)
		{
			case 'square', 'sprite', 'animatedSprite':
				obj.name = name;
				obj.x = x;
				obj.y = y;
				obj.scale = scale;
				obj.scroll = scroll;
				obj.alpha = alpha;
				obj.angle = angle;
				obj.color = color;
				obj.filters = filters;

				if(type != 'square')
				{
					obj.flipX = flipX;
					obj.flipY = flipY;
					obj.image = image;
					obj.antialiasing = antialiasing;
					if(type == 'animatedSprite')
					{
						obj.animations = animations;
						obj.firstAnimation = firstAnimation;
					}
				}
		}
		return obj;
	}

	public function update(curFilters:Int, elapsed:Float)
	{
		if((curFilters & filters) != 0 || StageEditorMetaSprite.reservedNames.contains(type))
			sprite.update(elapsed);
	}

	public function draw(curFilters:Int)
	{
		if((curFilters & filters) != 0 || StageEditorMetaSprite.reservedNames.contains(type))
			sprite.draw();
	}
}

class StageEditorAnimationSubstate extends MusicBeatSubstate
{
	var originalZoom:Float;
	var originalCamPoint:FlxPoint = FlxPoint.get();
	var originalPosition:FlxPoint = FlxPoint.get();
	var originalCamTarget:FlxObject;
	var originalAlpha:Float = 1;
	public var target:StageEditorMetaSprite;

	var curAnim:Int = 0;
	var animsTxtGroup:FlxTypedGroup<FlxText>;

	var UI_animationbox:FlxUITabMenu;
	var camHUD:FlxCamera;
	var inputTexts:Array<FlxUIInputText> = [];

	public function new(camHUD:FlxCamera)
	{
		super();
		this.camHUD = camHUD;

		var grid:FlxBackdrop = new FlxBackdrop(FlxGridOverlay.createGrid(50, 50, 100, 100, true, 0xFFAAAAAA, 0xFF666666));
		add(grid);

		animsTxtGroup = new FlxTypedGroup<FlxText>();
		animsTxtGroup.cameras = [camHUD];
		add(animsTxtGroup);

		UI_animationbox = new FlxUITabMenu(null, [{name: 'Animations', label: 'Animations'}], true);
		UI_animationbox.resize(300, 250);
		UI_animationbox.x = FlxG.width - 320;
		UI_animationbox.y = 40;
		UI_animationbox.cameras = [camHUD];
		UI_animationbox.scrollFactor.set();
		add(UI_animationbox);
		addAnimationsUI();
		UI_animationbox.cameras = [camHUD];

		openCallback = function()
		{
			#if mobile
			addTouchPad('LEFT_FULL', 'CHARACTER_EDITOR');
			addTouchPadCamera();
			#end

			UI_animationbox.cameras = [camHUD];
			animsTxtGroup.cameras = [camHUD];

			curAnim = 0;
			originalZoom = FlxG.camera.zoom;
			originalCamPoint.set(FlxG.camera.scroll.x, FlxG.camera.scroll.y);
			originalPosition.set(target.x, target.y);
			originalCamTarget = FlxG.camera.target;
			originalAlpha = target.alpha;
			FlxG.camera.zoom = 0.5;
			FlxG.camera.scroll.set(0, 0);

			target.alpha = 1;
			target.sprite.screenCenter();
			add(target.sprite);
			reloadAnimList();
			trace('Opened substate');
		};

		closeCallback = function()
		{
			#if mobile
			removeTouchPad();
			#end

			FlxG.camera.zoom = originalZoom;
			FlxG.camera.scroll.set(originalCamPoint.x, originalCamPoint.y);
			FlxG.camera.target = originalCamTarget;

			target.x = originalPosition.x;
			target.y = originalPosition.y;
			target.alpha = originalAlpha;
			remove(target.sprite);

			if(target.animations.length > 0)
			{
				if(target.firstAnimation == null) target.firstAnimation = target.animations[0].anim;
				playAnim(target.firstAnimation);
			}
		};
	}

	function targetSprite():StageEditorSprite
		return Std.isOfType(target.sprite, StageEditorSprite) ? cast target.sprite : null;

	var animationDropDown:FlxUIDropDownMenu;
	var animationInputText:FlxUIInputText;
	var animationNameInputText:FlxUIInputText;
	var animationIndicesInputText:FlxUIInputText;
	var animationFramerate:FlxUINumericStepper;
	var animationLoopCheckBox:FlxUICheckBox;
	var mainAnimTxt:FlxText;
	function addAnimationsUI()
	{
		var tab_group = new FlxUI(null, UI_animationbox);
		tab_group.name = 'Animations';

		animationInputText = new FlxUIInputText(15, 85, 80, '', 8);
		animationNameInputText = new FlxUIInputText(animationInputText.x, animationInputText.y + 35, 150, '', 8);
		animationIndicesInputText = new FlxUIInputText(animationNameInputText.x, animationNameInputText.y + 40, 250, '', 8);
		animationFramerate = new FlxUINumericStepper(animationInputText.x + 170, animationInputText.y, 1, 24, 0, 240, 0);
		animationLoopCheckBox = new FlxUICheckBox(animationNameInputText.x + 170, animationNameInputText.y - 1, null, null, 'Should it Loop?', 100);
		inputTexts = [animationInputText, animationNameInputText, animationIndicesInputText];

		animationDropDown = new FlxUIDropDownMenu(15, animationInputText.y - 55, FlxUIDropDownMenu.makeStrIdLabelArray([''], true), function(id:String) {
			var selectedAnimation:Int = Std.parseInt(id);
			if(target == null || target.animations == null) return;

			var anim:AnimArray = target.animations[selectedAnimation];
			if(anim == null) return;

			curAnim = selectedAnimation;
			playAnim(anim.anim, true);
			updateTextColors();

			animationInputText.text = anim.anim;
			animationNameInputText.text = anim.name;
			animationLoopCheckBox.checked = anim.loop;
			animationFramerate.value = anim.fps;

			if(anim.indices != null)
			{
				var indicesStr:String = anim.indices.toString();
				animationIndicesInputText.text = indicesStr.substr(1, indicesStr.length - 2);
			}
			else animationIndicesInputText.text = '';
		});

		mainAnimTxt = new FlxText(160, animationDropDown.y - 18, 0, 'Main Anim.: ');
		var initAnimButton:FlxUIButton = StageEditorState.makeButton(160, animationDropDown.y, 'Main Animation', 110, function() {
			var anim:AnimArray = target.animations[curAnim];
			if(anim == null) return;

			mainAnimTxt.text = 'Main Anim.: ${anim.anim}';
			target.firstAnimation = anim.anim;
		});
		tab_group.add(mainAnimTxt);
		tab_group.add(initAnimButton);

		var addUpdateButton:FlxUIButton = StageEditorState.makeButton(40, animationIndicesInputText.y + 35, 'Add/Update', 90, function() {
			if(animationInputText.text == '') return;

			var spr:StageEditorSprite = targetSprite();
			if(spr == null) return;

			var indices:Array<Int> = [];
			var indicesStr:Array<String> = animationIndicesInputText.text.trim().split(',');
			if(indicesStr.length > 1) {
				for (i in 0...indicesStr.length) {
					var index:Null<Int> = Std.parseInt(indicesStr[i]);
					if(indicesStr[i] != null && indicesStr[i] != '' && index != null && index > -1) {
						indices.push(index);
					}
				}
			}

			var lastOffsets:Array<Int> = null;
			for (anim in target.animations.copy())
				if(animationInputText.text == anim.anim)
				{
					lastOffsets = anim.offsets;
					spr.animOffsets.remove(animationInputText.text);
					spr.animation.remove(animationInputText.text);
					target.animations.remove(anim);
				}

			var addedAnim:AnimArray = {
				anim: animationInputText.text,
				name: animationNameInputText.text,
				fps: Math.round(animationFramerate.value),
				loop: animationLoopCheckBox.checked,
				indices: indices,
				offsets: lastOffsets
			};

			if(addedAnim.indices != null && addedAnim.indices.length > 0)
				spr.animation.addByIndices(addedAnim.anim, addedAnim.name, addedAnim.indices, '', addedAnim.fps, addedAnim.loop);
			else
				spr.animation.addByPrefix(addedAnim.anim, addedAnim.name, addedAnim.fps, addedAnim.loop);

			if(lastOffsets != null && lastOffsets.length > 1)
				spr.addOffset(addedAnim.anim, lastOffsets[0], lastOffsets[1]);

			target.animations.push(addedAnim);
			reloadAnimList();
			playAnim(addedAnim.anim, true);

			curAnim = target.animations.length - 1;
			updateTextColors();
			trace('Added/Updated animation: ' + animationInputText.text);
		});

		var removeButton:FlxUIButton = StageEditorState.makeButton(160, animationIndicesInputText.y + 35, 'Remove', 90, function()
		{
			var tSpr:StageEditorSprite = targetSprite();
			if(tSpr == null) return;

			for (anim in target.animations)
			{
				if(animationInputText.text == anim.anim)
				{
					var resetAnim:Bool = false;
					if(tSpr.animation.curAnim != null && anim.anim == tSpr.animation.curAnim.name) resetAnim = true;

					if(tSpr.animOffsets.exists(anim.anim))
						tSpr.animOffsets.remove(anim.anim);

					target.animations.remove(anim);
					tSpr.animation.remove(anim.anim);

					if(resetAnim && target.animations.length > 0)
					{
						curAnim = StageEditorState.wrapInt(curAnim, 0, target.animations.length-1);
						playAnim(target.animations[curAnim].anim, true);
						updateTextColors();
					}
					else if(target.animations.length < 1)
						target.sprite.animation.curAnim = null;

					trace('Removed animation: ' + animationInputText.text);
					reloadAnimList();
					break;
				}
			}
		});

		tab_group.add(new FlxText(animationDropDown.x, animationDropDown.y - 18, 0, 'Animations:'));
		tab_group.add(new FlxText(animationInputText.x, animationInputText.y - 18, 0, 'Animation name:'));
		tab_group.add(new FlxText(animationFramerate.x, animationFramerate.y - 18, 0, 'Framerate:'));
		tab_group.add(new FlxText(animationNameInputText.x, animationNameInputText.y - 18, 0, 'Animation Symbol Name/Tag:'));
		tab_group.add(new FlxText(animationIndicesInputText.x, animationIndicesInputText.y - 18, 0, 'ADVANCED - Animation Indices:'));

		tab_group.add(animationInputText);
		tab_group.add(animationNameInputText);
		tab_group.add(animationIndicesInputText);
		tab_group.add(animationFramerate);
		tab_group.add(animationLoopCheckBox);
		tab_group.add(addUpdateButton);
		tab_group.add(removeButton);
		tab_group.add(animationDropDown);

		UI_animationbox.addGroup(tab_group);
	}

	function reloadAnimList()
	{
		if(target.animations == null) target.animations = [];
		else if(target.animations.length > 0) playAnim(target.animations[0].anim, true);
		curAnim = 0;

		for (text in animsTxtGroup)
			text.kill();

		var spr:StageEditorSprite = targetSprite();
		if(target.animations.length > 0)
		{
			if(target.firstAnimation == null || !target.sprite.animation.exists(target.firstAnimation))
				target.firstAnimation = target.animations[0].anim;

			mainAnimTxt.text = 'Main Anim.: ${target.firstAnimation}';
		}
		else
		{
			target.firstAnimation = null;
			mainAnimTxt.text = '(No Main Animation)';
		}

		for (num => anim in target.animations)
		{
			var text:FlxText = animsTxtGroup.recycle(FlxText);
			text.x = 10;
			text.y = 32 + (20 * num);
			text.fieldWidth = 400;
			text.fieldHeight = 20;
			if(anim.offsets != null && spr != null)
				text.text = '${anim.anim}: ${spr.animOffsets.get(anim.anim)}';
			else
				text.text = '${anim.anim}: No offsets';

			text.setFormat(null, 16, FlxColor.WHITE, LEFT, OUTLINE_FAST, FlxColor.BLACK);
			text.scrollFactor.set();
			text.borderSize = 1;
			animsTxtGroup.add(text);
		}
		updateTextColors();
		reloadAnimationDropDown();
	}

	function reloadAnimationDropDown() {
		var animList:Array<String> = [];
		for (anim in target.animations) animList.push(anim.anim);
		if(animList.length < 1) animList.push('NO ANIMATIONS'); //Prevents crash

		animationDropDown.setData(FlxUIDropDownMenu.makeStrIdLabelArray(animList, true));
	}

	inline function updateTextColors()
	{
		for (num in 0...animsTxtGroup.members.length)
		{
			var text:FlxText = animsTxtGroup.members[num];
			if(text == null) continue;

			text.color = FlxColor.WHITE;
			if(num == curAnim) text.color = FlxColor.LIME;
		}
	}

	function playAnim(name:String, force:Bool = false)
	{
		var spr:StageEditorSprite = targetSprite();
		if(spr != null) spr.playAnim(name, force);
	}

	function isTyping():Bool
	{
		for (input in inputTexts)
			if(input.hasFocus)
				return true;
		return false;
	}

	final minZoom = 0.25;
	final maxZoom = 2;
	var holdingArrowsTime:Float = 0;
	var holdingArrowsElapsed:Float = 0;
	override function update(elapsed:Float)
	{
		super.update(elapsed);

		var typing:Bool = isTyping() || StageEditorState.stepperFocused(animationFramerate);
		StageEditorState.setTypingKeys(typing);
		if(typing) return;

		var tBack = false; var tPrev = false; var tNext = false; var tHelp = false; var tHud = false; var tQuad = false;
		var tG = false; var tC = false; var tReset = false; var tZoomIn = false; var tZoomOut = false;
		var tLeft = false; var tRight = false; var tUp = false; var tDown = false;
		var tLeftP = false; var tRightP = false; var tUpP = false; var tDownP = false;
		#if mobile
		if(touchPad != null)
		{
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

		// ANIMATION SCROLLING
		if(target.animations.length > 1)
		{
			var changedAnim:Bool = false;
			if(FlxG.keys.justPressed.W || tPrev) { curAnim--; changedAnim = true; }
			else if(FlxG.keys.justPressed.S || tNext) { curAnim++; changedAnim = true; }
			else if(FlxG.keys.justPressed.SPACE) changedAnim = true;

			if(changedAnim)
			{
				curAnim = StageEditorState.wrapInt(curAnim, 0, target.animations.length-1);
				playAnim(target.animations[curAnim].anim, true);
				updateTextColors();
			}
		}

		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		var shiftMultBig:Float = 1;
		if(FlxG.keys.pressed.SHIFT || tC)
		{
			shiftMult = 4;
			shiftMultBig = 10;
		}
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.25;

		// OFFSET
		var spr:StageEditorSprite = targetSprite();
		if(spr != null && spr.animation.curAnim != null)
		{
			var anim:String = spr.animation.curAnim.name;
			var changedOffset = false;
			var moveKeysP = [FlxG.keys.justPressed.LEFT || (tLeftP && !tG), FlxG.keys.justPressed.RIGHT || (tRightP && !tG), FlxG.keys.justPressed.UP || (tUpP && !tG), FlxG.keys.justPressed.DOWN || (tDownP && !tG)];
			var moveKeys = [FlxG.keys.pressed.LEFT || (tLeft && !tG), FlxG.keys.pressed.RIGHT || (tRight && !tG), FlxG.keys.pressed.UP || (tUp && !tG), FlxG.keys.pressed.DOWN || (tDown && !tG)];
			if(moveKeysP.contains(true))
			{
				if(spr.animOffsets.get(anim) != null)
				{
					spr.offset.x += ((moveKeysP[0] ? 1 : 0) - (moveKeysP[1] ? 1 : 0)) * shiftMultBig;
					spr.offset.y += ((moveKeysP[2] ? 1 : 0) - (moveKeysP[3] ? 1 : 0)) * shiftMultBig;
				}
				else spr.offset.x = spr.offset.y = 0;
				changedOffset = true;
			}

			if(moveKeys.contains(true))
			{
				holdingArrowsTime += elapsed;
				if(holdingArrowsTime > 0.6)
				{
					holdingArrowsElapsed += elapsed;
					while(holdingArrowsElapsed > (1/60))
					{
						if(spr.animOffsets.get(anim) != null)
						{
							spr.offset.x += ((moveKeys[0] ? 1 : 0) - (moveKeys[1] ? 1 : 0)) * shiftMultBig;
							spr.offset.y += ((moveKeys[2] ? 1 : 0) - (moveKeys[3] ? 1 : 0)) * shiftMultBig;
						}
						else spr.offset.x = spr.offset.y = 0;
						holdingArrowsElapsed -= (1/60);
						changedOffset = true;
					}
				}
			}
			else holdingArrowsTime = 0;

			if(FlxG.mouse.pressedRight && (FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0))
			{
				spr.offset.x -= FlxG.mouse.deltaScreenX;
				spr.offset.y -= FlxG.mouse.deltaScreenY;
				changedOffset = true;
			}

			if (FlxG.keys.justPressed.R || (tReset && tC))
			{
				target.animations[curAnim].offsets = null;
				spr.animOffsets.remove(anim);
				spr.updateHitbox();
				animsTxtGroup.members[curAnim].text = '${anim}: No offsets';
			}

			if(changedOffset)
			{
				var offX = Math.round(spr.offset.x);
				var offY = Math.round(spr.offset.y);

				spr.addOffset(anim, offX, offY);
				target.animations[curAnim].offsets = [offX, offY];
				animsTxtGroup.members[curAnim].text = '${anim}: ${spr.animOffsets.get(anim)}';
			}
		}
		else
		{
			holdingArrowsTime = 0;
			holdingArrowsElapsed = 0;
		}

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
		}

		if(FlxG.keys.justPressed.R || (tReset && !tC))
			FlxG.camera.zoom = 0.5;
		else if (FlxG.keys.pressed.E || tZoomIn)
			FlxG.camera.zoom = Math.min(maxZoom, FlxG.camera.zoom + elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);
		else if (FlxG.keys.pressed.Q || tZoomOut)
			FlxG.camera.zoom = Math.max(minZoom, FlxG.camera.zoom - elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);

		if(FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justReleased.BACK #end || tBack)
		{
			persistentDraw = true;
			close();
		}
	}

	override function destroy()
	{
		originalCamPoint = FlxDestroyUtil.put(originalCamPoint);
		originalPosition = FlxDestroyUtil.put(originalPosition);
		super.destroy();
	}
}

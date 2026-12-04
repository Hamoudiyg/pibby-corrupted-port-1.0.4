package states;

import flixel.FlxObject;
import flixel.effects.FlxFlicker;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import states.editors.MasterEditorMenu;
import options.OptionsState;
import flixel.text.FlxText;
import objects.Cursor;
import objects.Cursor.CursorMode;
import openfl.display.BitmapData;
#if mobile
import mobile.backend.MobileScaleMode;
import mobile.backend.TouchUtil;
#end

enum MainMenuColumn
{
	LEFT;
	CENTER;
	RIGHT;
}

class MainMenuState extends MusicBeatState
{
	public static var fnfVersion:String = '0.2.8';
	public static var plusEngineVersion:String = '1.3';
	public static var psychEngineVersion:String = "1.0.4 (" + plusEngineVersion + ")";
	public static var curSelected:Int = 0;
	public static var curColumn:MainMenuColumn = MainMenuColumn.CENTER;

	public var allowMouse:Bool = true;

	public var menuItems:PlusMainMenuItemGroup;
	public var leftWatermarkText:FlxText;
	public var leftItem:FlxSprite;
	public var rightItem:FlxSprite;

	static inline final INTERFERENCE_ATLAS:String = 'menus/titlescreen/menuInterference';
	static inline final MENU_CHAR_ATLAS:String = 'menus/main_menu/menuChar';
	static inline final OP_MENU_CHAR_IMG:String = 'menus/main_menu/opmenuChar';

	inline function safeX(x:Float):Float
	{
		#if mobile
		return MobileScaleMode.getHorizontalOffset() + x;
		#else
		return x;
		#end
	}

	inline function safeWidth():Float
	{
		#if mobile
		return MobileScaleMode.getSafeWidth();
		#else
		return FlxG.width;
		#end
	}

	public var optionShit:Array<String> = ['story_mode', 'freeplay', 'credits', 'options'];

	public var leftOption:String = null;
	public var rightOption:String = null;

	public var interferenceBg:FlxSprite;
	public var menuChar:FlxSprite;
	public var magenta:FlxSprite;
	public var camFollow:FlxObject;
	private var usePlusLayout:Bool = false;
	private var plusLogo:FlxSprite;
	private var plusVizBars:FlxTypedGroup<FlxSprite>;
	private static inline var PLUS_VIZ_BAR_COUNT:Int = 30;

	static var showOutdatedWarning:Bool = true;
	static var updateWarningShown:Bool = false;

	override function create()
	{
		super.create();
		usePlusLayout = false;

		Mods.loadTopMod();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence(Language.getPhrase('states.main_menu.presence', 'In the Menus'), null);
		#end

		persistentUpdate = persistentDraw = true;

		interferenceBg = new FlxSprite(0, 0);
		interferenceBg.frames = Paths.getSparrowAtlas(INTERFERENCE_ATLAS);
		if (interferenceBg.frames != null)
		{
			interferenceBg.animation.addByPrefix('static', 'thing', 24, true);
			interferenceBg.animation.play('static');
		}
		else
		{
			interferenceBg.makeGraphic(1, 1, FlxColor.BLACK);
		}
		interferenceBg.setGraphicSize(FlxG.width, FlxG.height);
		interferenceBg.updateHitbox();
		interferenceBg.scrollFactor.set();
		interferenceBg.antialiasing = ClientPrefs.data.antialiasing;
		add(interferenceBg);

		camFollow = new FlxObject(FlxG.width * 0.5, FlxG.height * 0.5, 1, 1);
		add(camFollow);

		magenta = new FlxSprite(-80).loadGraphic(Paths.image('menuDesat'));
		magenta.antialiasing = ClientPrefs.data.antialiasing;
		magenta.scrollFactor.set();
		magenta.setGraphicSize(Std.int(magenta.width * 1.175));
		magenta.updateHitbox();
		magenta.screenCenter();
		magenta.visible = false;
		magenta.color = 0xFF9B26E8;
		add(magenta);

		menuChar = new FlxSprite(0, 0);
		menuChar.frames = Paths.getSparrowAtlas(MENU_CHAR_ATLAS);
		if (menuChar.frames != null)
		{
			menuChar.animation.addByPrefix('idle', 'menuChar', 12, true);
			menuChar.animation.play('idle');
		}
		else if (Paths.image(OP_MENU_CHAR_IMG) != null)
		{
			menuChar.loadGraphic(Paths.image(OP_MENU_CHAR_IMG));
		}
		else
		{
			menuChar.makeGraphic(304, 304, FlxColor.TRANSPARENT);
		}

		menuChar.setGraphicSize(Std.int(menuChar.width * 1.35));
		menuChar.updateHitbox();
		menuChar.clipRect = FlxRect.get(0, 0, menuChar.frameWidth * 0.51, menuChar.frameHeight);
		menuChar.x = safeX(safeWidth() - (menuChar.width * 0.51) - 135);
		menuChar.y = (FlxG.height - menuChar.height) * 0.42;
		menuChar.scrollFactor.set();
		menuChar.antialiasing = ClientPrefs.data.antialiasing;
		add(menuChar);

		menuItems = new PlusMainMenuItemGroup();
		add(menuItems);

		for (num => option in optionShit)
		{
			var item:FlxSprite = createMenuItem(option, safeX(76), 112 + (num * 130));
			item.ID = num;
		}

		var buildLine:String = BuildInfo.versionLine();
		var hasBuildLine:Bool = buildLine.length > 0;
		var psychVer:FlxText = new FlxText(safeX(12), FlxG.height - (hasBuildLine ? 64 : 44), 0,
			Language.getPhrase('states.main_menu.version.psych_engine', 'Psych Engine v{1}', [psychEngineVersion]), 12);
		psychVer.scrollFactor.set();
		psychVer.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(psychVer);

		var fnfVer:FlxText = new FlxText(safeX(12), FlxG.height - (hasBuildLine ? 44 : 24), 0,
			"Pibby Corrupted v" + fnfVersion, 12);
		fnfVer.scrollFactor.set();
		fnfVer.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		leftWatermarkText = fnfVer;
		add(fnfVer);

		if (hasBuildLine)
		{
			var buildVer:FlxText = new FlxText(safeX(12), FlxG.height - 24, 0, buildLine, 12);
			buildVer.scrollFactor.set();
			buildVer.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			add(buildVer);
		}

		curColumn = MainMenuColumn.CENTER;
		changeItem();

		#if ACHIEVEMENTS_ALLOWED
		var leDate = Date.now();
		if (leDate.getDay() == 5 && leDate.getHours() >= 18)
			Achievements.unlock('friday_night_play');

		#if MODS_ALLOWED
		Achievements.reloadList();
		#end
		#end

		#if CHECK_FOR_UPDATES
		tryShowOutdatedWarning();
		#end
		#if MODS_ALLOWED
		tryShowModSecurityWarning();
		#end

		FlxG.camera.follow(camFollow, null, 0.15);
		camFollow.setPosition(FlxG.width * 0.5, FlxG.height * 0.5);

		addTouchPad('UP_DOWN', 'A_B_E');
		addTouchPadCamera();
	}

	function createPlusDecor():Void {}

	function animatePlusEntrance():Void {}

	function updatePlusDecor():Void {}

	#if MODS_ALLOWED
	function tryShowModSecurityWarning():Void
	{
		if (selectedSomethin || subState != null)
			return;

		var pending:Array<String> = backend.SecurityReview.getPendingMods();
		if (pending.length < 1)
			return;

		persistentUpdate = false;
		openSubState(backend.SecurityReview.createPrompt(pending));
	}
	#end

	#if CHECK_FOR_UPDATES
	function tryShowOutdatedWarning():Void
	{
		if (!showOutdatedWarning || !ClientPrefs.data.checkForUpdates || updateWarningShown || selectedSomethin)
			return;

		if (CoolUtil.hasUpdate && CoolUtil.latestVersion != plusEngineVersion)
		{
			substates.OutdatedSubState.updateVersion = CoolUtil.latestVersion;
			persistentUpdate = false;
			updateWarningShown = true;
			openSubState(backend.ScriptableSubstate.tryCreate('OutdatedSubState', new substates.OutdatedSubState()));
		}
	}
	#end

	function getDisplayLabel(name:String):String
	{
		return switch (name)
		{
			case 'story_mode': 'STORY';
			case 'freeplay': 'FREEPLAY';
			case 'credits': 'CREDITS';
			case 'options': 'OPTIONS';
			default: name.toUpperCase();
		};
	}

	function createMenuItem(name:String, x:Float, y:Float):FlxSprite
	{
		var menuItem:FlxSprite = new FlxSprite(x, y);
		try
		{
			menuItem.frames = Paths.getSparrowAtlas('mainmenu/menu_$name');
		}
		catch (e:Dynamic)
		{
			menuItem.frames = loadMenuAtlasFromDisk(name);
		}

		if (menuItem.frames != null)
		{
			menuItem.animation.addByPrefix('idle', '$name idle', 24, true);
			menuItem.animation.addByPrefix('selected', '$name selected', 24, true);
			menuItem.animation.play('idle');
		}
		else
		{
			var fallbackBitmap:Null<BitmapData> = loadMenuBitmapFromDisk(name);
			if (fallbackBitmap != null)
			{
				menuItem.loadGraphic(fallbackBitmap);
			}
			else
			{
				var labelText:FlxText = new FlxText(0, 0, 0, getDisplayLabel(name), 54);
				labelText.setFormat(Paths.font("vcr.ttf"), 54, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, 0xFF1A0626);
				labelText.borderSize = 2;
				menuItem.loadGraphic(labelText.pixels);
			}
		}
		menuItem.updateHitbox();

		menuItem.antialiasing = ClientPrefs.data.antialiasing;
		menuItem.scrollFactor.set();
		menuItems.add(menuItem);
		return menuItem;
	}

	function loadMenuAtlasFromDisk(name:String):Null<FlxAtlasFrames>
	{
		var base:String = 'assets/shared/images/mainmenu/menu_$name';
		var png:String = '$base.png';
		var xml:String = '$base.xml';

		if (!FileSystem.exists(png) || !FileSystem.exists(xml))
			return null;

		try
		{
			var bitmap:BitmapData = BitmapData.fromFile(png);
			if (bitmap == null)
				return null;
			return FlxAtlasFrames.fromSparrow(bitmap, File.getContent(xml));
		}
		catch (e:Dynamic)
		{
			trace('Direct main menu atlas failed for $name: $e');
		}

		return null;
	}

	function loadMenuBitmapFromDisk(name:String):Null<BitmapData>
	{
		var png:String = 'assets/shared/images/mainmenu/menu_$name.png';
		if (!FileSystem.exists(png))
			return null;

		try
		{
			return BitmapData.fromFile(png);
		}
		catch (e:Dynamic)
		{
			trace('Direct main menu image failed for $name: $e');
		}

		return null;
	}

	function triggerOption(option:String, item:FlxSprite):Void
	{
		FlxG.sound.play(Paths.sound('confirmMenu'));
		selectedSomethin = true;
		FlxG.mouse.visible = false;

		if (ClientPrefs.data.flashing)
			FlxFlicker.flicker(magenta, 1.1, 0.15, false);

		FlxFlicker.flicker(item, 1, 0.06, false, false, function(flick:FlxFlicker)
		{
			switch (option)
			{
				case 'story_mode':
					MusicBeatState.switchState(backend.ScriptableState.tryCreateLazy('StoryMenuState', function() return new StoryMenuState()));
				case 'freeplay':
					MusicBeatState.switchState(FreeplayStateSelector.create());
				case 'credits':
					MusicBeatState.switchState(backend.ScriptableState.tryCreateLazy('CreditsState', function() return new CreditsState()));
				case 'options':
					MusicBeatState.switchState(OptionsState.createSelected());
					OptionsState.onPlayState = false;
					if (PlayState.SONG != null)
					{
						Reflect.setField(PlayState.SONG, 'arrowSkin', null);
						Reflect.setField(PlayState.SONG, 'splashSkin', null);
						PlayState.stageUI = 'normal';
					}
				default:
					trace('Menu Item ${option} doesn\'t do anything');
					selectedSomethin = false;
					if (item != null)
						item.visible = true;
			}
		});

		for (memb in menuItems)
		{
			if (memb == item)
				continue;

			FlxTween.tween(memb, {alpha: 0}, 0.4, {ease: FlxEase.quadOut});
		}
	}

	var selectedSomethin:Bool = false;
	var timeNotMoving:Float = 0;

	override function update(elapsed:Float)
	{
		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.8)
			FlxG.sound.music.volume = Math.min(FlxG.sound.music.volume + 0.5 * elapsed, 0.8);

		#if CHECK_FOR_UPDATES
		tryShowOutdatedWarning();
		#end

		if (!selectedSomethin && !isMenuInputBlocked())
		{
			if (controls.UI_UP_P || (touchPad != null && touchPad.buttonUp.justPressed))
				changeItem(-1);
			if (controls.UI_DOWN_P || (touchPad != null && touchPad.buttonDown.justPressed))
				changeItem(1);

			if (FlxG.mouse.wheel != 0)
				changeItem(-FlxG.mouse.wheel);

			var pointerJustPressed:Bool = FlxG.mouse.justPressed;
			var pointerX:Float = FlxG.mouse.viewX;
			var pointerY:Float = FlxG.mouse.viewY;

			#if mobile
			if (!pointerJustPressed && TouchUtil.justPressed)
			{
				var touch = FlxG.touches.getFirst();
				if (touch != null)
				{
					pointerJustPressed = true;
					pointerX = touch.x;
					pointerY = touch.y;
				}
			}
			#end

			var tappedItemIndex:Int = -1;
			if (pointerJustPressed)
			{
				var tapPoint:FlxPoint = FlxPoint.get(pointerX, pointerY);
				for (i in 0...optionShit.length)
				{
					var memb:FlxSprite = menuItems.members[i];
					if (memb != null && memb.overlapsPoint(tapPoint, true, FlxG.camera))
					{
						tappedItemIndex = i;
						break;
					}
				}
				tapPoint.put();
			}

			if (tappedItemIndex != -1)
			{
				curSelected = tappedItemIndex;
				changeItem();
				triggerOption(optionShit[curSelected], menuItems.members[curSelected]);
				super.update(elapsed);
				return;
			}

			var allowMouse:Bool = allowMouse;
			if (allowMouse
				&& ((FlxG.mouse.deltaViewX != 0 && FlxG.mouse.deltaViewY != 0)
					|| FlxG.mouse.justPressed))
			{
				allowMouse = false;
				FlxG.mouse.visible = true;
				timeNotMoving = 0;

				var dist:Float = -1;
				var distItem:Int = -1;
				for (i in 0...optionShit.length)
				{
					var memb:FlxSprite = menuItems.members[i];
					if (memb != null && FlxG.mouse.overlaps(memb))
					{
						var distance:Float = Math.sqrt(Math.pow(memb.getGraphicMidpoint().x - FlxG.mouse.viewX, 2)
							+ Math.pow(memb.getGraphicMidpoint().y - FlxG.mouse.viewY, 2));
						if (dist < 0 || distance < dist)
						{
							dist = distance;
							distItem = i;
							allowMouse = true;
						}
					}
				}

				if (distItem != -1 && distItem != curSelected)
				{
					curSelected = distItem;
					changeItem();
				}
			}
			else
			{
				timeNotMoving += elapsed;
				if (timeNotMoving > 2)
					FlxG.mouse.visible = false;
			}

			if (this.allowMouse && FlxG.mouse.visible && menuItems != null)
			{
				for (item in menuItems.members)
				{
					if (item != null && FlxG.mouse.overlaps(item))
					{
						Cursor.requestMode(CursorMode.Pointer);
						break;
					}
				}
			}

			var pressedBack:Bool = controls.BACK #if android || FlxG.android.justReleased.BACK || (touchPad != null && touchPad.buttonB.justPressed) #end;
			if (pressedBack)
			{
				selectedSomethin = true;
				FlxG.mouse.visible = false;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(backend.ScriptableState.tryCreateLazy('TitleState', function() return new TitleState()));
			}

			var pressedAccept:Bool = controls.ACCEPT #if mobile || (touchPad != null && touchPad.buttonA.justPressed) #end;

			if (pressedAccept)
			{
				triggerOption(optionShit[curSelected], menuItems.members[curSelected]);
			}
			else if (controls.justPressed('debug_1') || (touchPad != null && touchPad.buttonE.justPressed))
			{
				selectedSomethin = true;
				FlxG.mouse.visible = false;
				MusicBeatState.switchState(backend.ScriptableState.tryCreate('MasterEditorMenu', new MasterEditorMenu()));
			}
		}

		super.update(elapsed);
	}

	override function beatHit():Void
	{
		super.beatHit();
	}

	function isMenuInputBlocked():Bool
	{
		if (menuItems == null)
			return false;
		return Reflect.field(menuItems, 'enabled') == false || Reflect.field(menuItems, 'busy') == true;
	}

	function changeItem(change:Int = 0)
	{
		curColumn = MainMenuColumn.CENTER;
		curSelected = FlxMath.wrap(curSelected + change, 0, optionShit.length - 1);
		FlxG.sound.play(Paths.sound('scrollMenu'));

		for (i in 0...menuItems.length)
		{
			var item:FlxSprite = menuItems.members[i];
			if (item == null)
				continue;

			if (item.animation != null && item.animation.getByName('idle') != null)
				item.animation.play('idle');

			var isSelected:Bool = (i == curSelected);
			item.alpha = isSelected ? 1.0 : 0.42;
			item.x = safeX(isSelected ? 148 : 76);
			item.scale.set(isSelected ? 1.06 : 1.0, isSelected ? 1.06 : 1.0);
			item.centerOffsets();
		}

		camFollow.setPosition(FlxG.width * 0.5, FlxG.height * 0.5);
	}
}

class PlusMainMenuItemGroup extends FlxTypedGroup<FlxSprite>
{
	public function new()
	{
		super();
	}

	public function addItem(id:String, item:FlxSprite):FlxSprite
	{
		return add(item);
	}
}
```[cite: 30, 35, 36, 37, 38]
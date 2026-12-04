package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;
import flixel.group.FlxGroup;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import haxe.Json;
import sys.io.File;
import objects.MenuItem;
import objects.MenuCharacter;
import options.GameplayChangersSubstate;
import substates.ResetScoreSubState;
import backend.StageData;
import mobile.input.TouchScrollHandler;
#if mobile
import mobile.backend.MobileScaleMode;
import mobile.backend.TouchUtil;
#end

typedef StoryJsonEntry =
{
	var asset:String;
	var offsetX:Float;
	var scale:Float;
	var flipX:Bool;
	var weekName:String;
}

class StoryMenuState extends MusicBeatState
{
	public static var weekCompleted:Map<String, Bool> = new Map<String, Bool>();

	public var scoreText:FlxText;

	public static var lastDifficultyName:String = '';

	public var curDifficulty:Int = 1;

	public var txtWeekTitle:FlxText;
	public var interferenceBg:FlxSprite;
	public var bgSprite:FlxSprite;
	public var bgIncomingSprite:FlxSprite;
	public var logoSprite:FlxSprite;
	public var logoIncomingSprite:FlxSprite;

	public static var curWeek:Int = 0;

	public var txtTracklist:FlxText;

	public var grpWeekText:FlxTypedGroup<MenuItem>;
	public var grpWeekCharacters:FlxTypedGroup<MenuCharacter>;

	public var grpLocks:FlxTypedGroup<FlxSprite>;

	public var difficultySelectors:FlxGroup;
	public var sprDifficulty:FlxSprite;
	public var leftArrow:FlxSprite;
	public var rightArrow:FlxSprite;

	public var loadedWeeks:Array<WeekData> = [];
	var storyEntries:Map<String, StoryJsonEntry> = new Map<String, StoryJsonEntry>();
	var touchHandler:TouchScrollHandler = new TouchScrollHandler();
	var isTransitioningWeek:Bool = false;
	var bgTween:FlxTween;
	var bgIncomingTween:FlxTween;
	var logoTween:FlxTween;
	var logoIncomingTween:FlxTween;

	static inline final TOUCH_DIFFICULTY_LEFT:Int = -2;
	static inline final TOUCH_DIFFICULTY_RIGHT:Int = -3;
	static inline final INTERFERENCE_ATLAS:String = 'menus/titlescreen/menuInterference';
	static inline final STORY_BG_PREFIX:String = 'menus/story_menu/backgrounds/';
	static inline final STORY_LOGO_PREFIX:String = 'menus/story_menu/logos/';

	static final orderedWeekIds:Array<String> = [
		'adventure-time',
		'steven-universe',
		'friday-night-funkin',
		'mlaatr',
		'steamboat-willie',
		'regular-show',
		'spongebob'
	];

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

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		persistentUpdate = persistentDraw = true;
		PlayState.isStoryMode = true;
		WeekData.reloadWeekFiles(true);
		loadStoryJsonData();
		orderLoadedWeeks();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence(Language.getPhrase('states.story_menu.presence', 'In the Menus'), null);
		#end

		final accept:String = (controls.mobileC) ? "A" : "ACCEPT";
		final reject:String = (controls.mobileC) ? "B" : "BACK";

		if (WeekData.weeksList.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchState(backend.ScriptableState.tryCreate('ErrorState',
				new states.ErrorState(Language.getPhrase('states.story_menu.errors.no_weeks',
					'NO WEEKS ADDED FOR STORY MODE\n\nPress {1} to go to the Week Editor Menu.\nPress {2} to return to Main Menu.', [accept, reject]),
					function() MusicBeatState.switchStateFactory(() -> new states.editors.WeekEditorState(), states.editors.WeekEditorState),
					function() MusicBeatState.switchState(MainMenuStateSelector.create()))));
			return;
		}

		interferenceBg = new FlxSprite(0, 0);
		interferenceBg.frames = Paths.getSparrowAtlas(INTERFERENCE_ATLAS);
		if (interferenceBg.frames != null)
		{
			interferenceBg.animation.addByPrefix('static', 'thing', 24, true);
			interferenceBg.animation.play('static');
		}
		else
		{
			interferenceBg.makeGraphic(1, 1, 0xFF0A0510);
		}
		interferenceBg.setGraphicSize(FlxG.width, FlxG.height);
		interferenceBg.updateHitbox();
		interferenceBg.scrollFactor.set();
		interferenceBg.antialiasing = ClientPrefs.data.antialiasing;
		add(interferenceBg);

		bgSprite = new FlxSprite(0, 0);
		bgSprite.scrollFactor.set();
		bgSprite.antialiasing = ClientPrefs.data.antialiasing;
		add(bgSprite);

		bgIncomingSprite = new FlxSprite(FlxG.width, 0);
		bgIncomingSprite.scrollFactor.set();
		bgIncomingSprite.antialiasing = ClientPrefs.data.antialiasing;
		bgIncomingSprite.visible = false;
		add(bgIncomingSprite);

		var ui_tex = Paths.getSparrowAtlas('campaign_menu_UI_assets');

		grpWeekText = new FlxTypedGroup<MenuItem>();
		grpWeekText.visible = false;
		add(grpWeekText);

		grpWeekCharacters = new FlxTypedGroup<MenuCharacter>();
		grpWeekCharacters.visible = false;

		grpLocks = new FlxTypedGroup<FlxSprite>();
		add(grpLocks);

		var num:Int = 0;
		var itemTargetY:Float = 0;
		for (i in 0...WeekData.weeksList.length)
		{
			var weekId:String = WeekData.weeksList[i];
			if (weekId == 'treasure-island' || weekId == 'extras-week')
				continue;

			var weekFile:WeekData = WeekData.weeksLoaded.get(weekId);
			if (weekFile == null)
				continue;
			var isLocked:Bool = weekIsLocked(weekId);
			if (!isLocked || !weekFile.hiddenUntilUnlocked)
			{
				loadedWeeks.push(weekFile);
				WeekData.setDirectoryFromWeek(weekFile);
				var weekThing:MenuItem = new MenuItem(0, 0, weekId);
				weekThing.y = ((weekThing.height + 20) * num);
				weekThing.ID = num;
				weekThing.targetY = itemTargetY;
				itemTargetY += Math.max(weekThing.height, 110) + 10;
				grpWeekText.add(weekThing);
				weekThing.screenCenter(X);

				if (isLocked)
				{
					var lock:FlxSprite = new FlxSprite(safeX(safeWidth() * 0.5) - 33, 64);
					lock.antialiasing = ClientPrefs.data.antialiasing;
					lock.frames = ui_tex;
					lock.animation.addByPrefix('lock', 'lock');
					lock.animation.play('lock');
					lock.ID = weekThing.ID;
					lock.visible = false;
					grpLocks.add(lock);
				}
				num++;
			}
		}

		orderLoadedWeeks();

		if (loadedWeeks.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchState(backend.ScriptableState.tryCreate('ErrorState',
				new states.ErrorState(Language.getPhrase('states.story_menu.errors.no_visible_weeks',
					'NO VISIBLE WEEKS AVAILABLE FOR STORY MODE\n\nPress {1} to return to Main Menu.', [reject]), null,
					function() MusicBeatState.switchState(MainMenuStateSelector.create()))));
			return;
		}

		if (curWeek >= loadedWeeks.length)
			curWeek = 0;
		if (curWeek < 0)
			curWeek = 0;

		logoSprite = new FlxSprite(0, 0);
		logoSprite.scrollFactor.set();
		logoSprite.antialiasing = ClientPrefs.data.antialiasing;
		add(logoSprite);

		logoIncomingSprite = new FlxSprite(FlxG.width, 0);
		logoIncomingSprite.scrollFactor.set();
		logoIncomingSprite.antialiasing = ClientPrefs.data.antialiasing;
		logoIncomingSprite.visible = false;
		add(logoIncomingSprite);

		WeekData.setDirectoryFromWeek(loadedWeeks[0]);
		var charArray:Array<String> = loadedWeeks[0].weekCharacters;
		for (char in 0...3)
		{
			var weekCharacterThing:MenuCharacter = new MenuCharacter(safeX((safeWidth() * 0.25) * (1 + char) - 150), charArray[char]);
			weekCharacterThing.y += 70;
			grpWeekCharacters.add(weekCharacterThing);
		}

		var selectBanner:FlxText = new FlxText(0, 52, FlxG.width, "SELECT", 56);
		selectBanner.setFormat(Paths.font("vcr.ttf"), 56, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, 0xFF000000);
		selectBanner.borderSize = 3;
		selectBanner.scrollFactor.set();
		add(selectBanner);

		scoreText = new FlxText(safeX(12), 10, 0,
			Language.getPhrase('states.story_menu.score', Language.getPhrase('week_score', 'WEEK SCORE: {1}'), [lerpScore]), 24);
		scoreText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, 0xFF000000);
		scoreText.borderSize = 2;
		scoreText.scrollFactor.set();

		txtWeekTitle = new FlxText(safeX(12), 42, 0, "", 24);
		txtWeekTitle.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, 0xFF000000);
		txtWeekTitle.borderSize = 2;
		txtWeekTitle.scrollFactor.set();

		txtTracklist = new FlxText(safeX(12), 74, 0, "", 20);
		txtTracklist.alignment = LEFT;
		txtTracklist.font = Paths.font("vcr.ttf");
		txtTracklist.color = FlxColor.WHITE;
		txtTracklist.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2);
		txtTracklist.scrollFactor.set();

		difficultySelectors = new FlxGroup();
		add(difficultySelectors);

		leftArrow = new FlxSprite(safeX(44), (FlxG.height - 85) * 0.5);
		leftArrow.antialiasing = ClientPrefs.data.antialiasing;
		leftArrow.frames = ui_tex;
		leftArrow.animation.addByPrefix('idle', "arrow left");
		leftArrow.animation.addByPrefix('press', "arrow push left");
		leftArrow.animation.play('idle');
		leftArrow.scrollFactor.set();
		difficultySelectors.add(leftArrow);

		Difficulty.resetList();
		if (lastDifficultyName == '')
		{
			lastDifficultyName = Difficulty.getDefault();
		}
		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));

		sprDifficulty = new FlxSprite(safeX(safeWidth() - 220), 10);
		sprDifficulty.antialiasing = ClientPrefs.data.antialiasing;
		sprDifficulty.scrollFactor.set();
		difficultySelectors.add(sprDifficulty);

		rightArrow = new FlxSprite(safeX(safeWidth() - 92), (FlxG.height - 85) * 0.5);
		rightArrow.antialiasing = ClientPrefs.data.antialiasing;
		rightArrow.frames = ui_tex;
		rightArrow.animation.addByPrefix('idle', 'arrow right');
		rightArrow.animation.addByPrefix('press', "arrow push right", 24, false);
		rightArrow.animation.play('idle');
		rightArrow.scrollFactor.set();
		difficultySelectors.add(rightArrow);

		add(txtTracklist);
		add(scoreText);
		add(txtWeekTitle);

		applyWeekVisuals(loadedWeeks[curWeek], 0, false);
		changeDifficulty();

		super.create();
		addTouchPad('LEFT_FULL', 'A_B_X_Y');
		addTouchPadCamera();
	}

	function loadStoryJsonData():Void
	{
		storyEntries.clear();
		var path:String = 'assets/shared/images/menus/story_menu/story.json';
		if (!FileSystem.exists(path))
			return;

		try
		{
			var raw:Dynamic = Json.parse(File.getContent(path));
			if (raw == null || raw.data == null)
				return;

			var arr:Array<Dynamic> = cast raw.data;
			for (item in arr)
			{
				if (item == null || item.length < 4)
					continue;
				var assetName:String = Std.string(item[0]);
				var offsetX:Float = item[1] != null ? Std.parseFloat(Std.string(item[1])) : 0;
				var scaleVal:Float = 1.0;
				var flipVal:Bool = false;
				if (item[2] != null && Std.isOfType(item[2], Array))
				{
					var opts:Array<Dynamic> = cast item[2];
					if (opts.length > 0 && opts[0] != null)
						scaleVal = Std.parseFloat(Std.string(opts[0]));
					if (opts.length > 1 && opts[1] != null)
						flipVal = (Std.string(opts[1]).toLowerCase() == 'true');
				}
				var weekName:String = Std.string(item[3]);
				var entry:StoryJsonEntry = {
					asset: assetName,
					offsetX: offsetX,
					scale: scaleVal,
					flipX: flipVal,
					weekName: weekName
				};
				storyEntries.set(weekName, entry);
				storyEntries.set(assetName, entry);
			}
		}
		catch (e:Dynamic)
		{
			trace('Failed to parse story.json: $e');
		}
	}

	function orderLoadedWeeks():Void
	{
		if (loadedWeeks.length <= 1)
			return;

		loadedWeeks.sort(function(a:WeekData, b:WeekData):Int
		{
			var idxA:Int = orderedWeekIds.indexOf(a.fileName);
			var idxB:Int = orderedWeekIds.indexOf(b.fileName);
			if (idxA == -1 && idxB == -1)
				return 0;
			if (idxA == -1)
				return 1;
			if (idxB == -1)
				return -1;
			return idxA - idxB;
		});
	}

	function resolveWeekAssetKey(week:WeekData):String
	{
		if (storyEntries.exists(week.fileName))
			return storyEntries.get(week.fileName).asset;

		return switch (week.fileName)
		{
			case 'steven-universe': 'steven';
			case 'regular-show': 'regular_show';
			case 'friday-night-funkin': 'fnf';
			case 'adventure-time': 'adventure_time';
			case 'mlaatr': 'jenny';
			case 'spongebob': 'spongebob';
			case 'steamboat-willie': 'steamboat_willie';
			default: week.fileName.split('-').join('_');
		};
	}

	function loadBackgroundForWeek(sprite:FlxSprite, week:WeekData):Void
	{
		var assetKey:String = resolveWeekAssetKey(week);
		var bgGraphic:FlxGraphic = Paths.image(STORY_BG_PREFIX + assetKey);
		if (bgGraphic == null && week.weekBackground != null && week.weekBackground.length > 0)
			bgGraphic = Paths.image(STORY_BG_PREFIX + week.weekBackground);
		if (bgGraphic == null && week.weekBackground != null && week.weekBackground.length > 0)
			bgGraphic = Paths.image('menubackgrounds/menu_' + week.weekBackground);

		if (bgGraphic != null)
		{
			sprite.loadGraphic(bgGraphic);
		}
		else
		{
			sprite.makeGraphic(FlxG.width, FlxG.height, 0xFF140822);
		}
		sprite.setGraphicSize(FlxG.width, FlxG.height);
		sprite.updateHitbox();
		sprite.color = FlxColor.WHITE;
		sprite.visible = true;
	}

	function loadLogoForWeek(sprite:FlxSprite, week:WeekData):Void
	{
		var assetKey:String = resolveWeekAssetKey(week);
		var logoBase:String = STORY_LOGO_PREFIX + assetKey + '_logo';
		var frames:FlxAtlasFrames = Paths.getSparrowAtlas(logoBase);
		sprite.visible = false;

		if (frames != null)
		{
			sprite.frames = frames;
			var animNames:Array<String> = [for (anim in frames.frames) anim.name];
			var chosenAnim:String = '';
			for (n in animNames)
			{
				if (n != null && n.length > 0)
				{
					chosenAnim = n;
					break;
				}
			}
			if (chosenAnim != '')
			{
				var prefix:String = chosenAnim.substr(0, chosenAnim.length - 4);
				if (prefix.length > 0)
				{
					sprite.animation.addByPrefix('idle', prefix, 24, true);
					sprite.animation.play('idle');
				}
			}
			sprite.visible = true;
		}
		else
		{
			var graphic:FlxGraphic = Paths.image(logoBase);
			if (graphic != null)
			{
				sprite.loadGraphic(graphic);
				sprite.visible = true;
			}
		}

		if (sprite.visible)
		{
			var targetW:Float = FlxG.width * 0.44;
			var baseScale:Float = Math.min(targetW / Math.max(sprite.width, 1), 0.72);
			if (storyEntries.exists(week.fileName))
			{
				var entry:StoryJsonEntry = storyEntries.get(week.fileName);
				if (entry.scale > 0)
					baseScale *= Math.min(Math.max(entry.scale, 0.55), 1.25);
				sprite.flipX = entry.flipX;
			}
			else
			{
				sprite.flipX = false;
			}
			sprite.scale.set(baseScale, baseScale);
			sprite.updateHitbox();
		}
	}

	function positionLogoAt(sprite:FlxSprite, baseX:Float):Void
	{
		sprite.x = baseX + (FlxG.width - sprite.width) * 0.5;
		sprite.y = (FlxG.height - sprite.height) * 0.62;
	}

	override function closeSubState()
	{
		persistentUpdate = true;
		changeWeek(0, false);
		super.closeSubState();
		removeTouchPad();
		addTouchPad('LEFT_FULL', 'A_B_X_Y');
		addTouchPadCamera();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (WeekData.weeksList.length < 1)
		{
			if (controls.BACK || (touchPad != null && touchPad.buttonB.justPressed) && !movedBack && !selectedWeek)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				movedBack = true;
				MusicBeatState.switchState(MainMenuStateSelector.create());
			}
			return;
		}

		if (intendedScore != lerpScore)
		{
			lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 30)));
			if (Math.abs(intendedScore - lerpScore) < 10)
				lerpScore = intendedScore;

			scoreText.text = Language.getPhrase('states.story_menu.score', Language.getPhrase('week_score', 'WEEK SCORE: {1}'), [lerpScore]);
		}

		if (!movedBack && !selectedWeek)
		{
			var changeDiff = false;
			if (controls.UI_UP_P || (touchPad != null && touchPad.buttonUp.justPressed))
			{
				changeWeek(-1);
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeDiff = true;
			}

			if (controls.UI_DOWN_P || (touchPad != null && touchPad.buttonDown.justPressed))
			{
				changeWeek(1);
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeDiff = true;
			}

			if (FlxG.mouse.wheel != 0)
			{
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
				changeWeek(-FlxG.mouse.wheel);
				changeDifficulty();
			}

			var rightHeld:Bool = controls.UI_RIGHT || (touchPad != null && touchPad.buttonRight.pressed);
			var leftHeld:Bool = controls.UI_LEFT || (touchPad != null && touchPad.buttonLeft.pressed);

			if (rightHeld)
			{
				rightArrow.animation.play('press');
				rightArrow.scale.set(1.18, 1.18);
			}
			else
			{
				rightArrow.animation.play('idle');
				rightArrow.scale.set(1.0, 1.0);
			}

			if (leftHeld)
			{
				leftArrow.animation.play('press');
				leftArrow.scale.set(1.18, 1.18);
			}
			else
			{
				leftArrow.animation.play('idle');
				leftArrow.scale.set(1.0, 1.0);
			}

			if (controls.UI_RIGHT_P || (touchPad != null && touchPad.buttonRight.justPressed))
			{
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeWeek(1);
				changeDifficulty();
			}
			else if (controls.UI_LEFT_P || (touchPad != null && touchPad.buttonLeft.justPressed))
			{
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeWeek(-1);
				changeDifficulty();
			}
			else if (changeDiff)
				changeDifficulty();

			if (FlxG.keys.justPressed.CONTROL || (touchPad != null && touchPad.buttonX.justPressed))
			{
				persistentUpdate = false;
				openSubState(backend.ScriptableSubstate.tryCreate('options.GameplayChangersSubstate', new GameplayChangersSubstate()));
				removeTouchPad();
			}
			else if (controls.RESET || (touchPad != null && touchPad.buttonY.justPressed))
			{
				persistentUpdate = false;
				openSubState(backend.ScriptableSubstate.tryCreate('ResetScoreSubState', new ResetScoreSubState('', curDifficulty, '', curWeek)));
				removeTouchPad();
			}
			else if (controls.ACCEPT || (touchPad != null && touchPad.buttonA.justPressed))
				selectWeek();
		}

		if ((controls.BACK || (touchPad != null && touchPad.buttonB.justPressed)) && !movedBack && !selectedWeek)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			movedBack = true;
			MusicBeatState.switchState(MainMenuStateSelector.create());
		}

		for (lock in grpLocks.members)
		{
			if (lock != null)
				lock.visible = weekIsLocked(loadedWeeks[curWeek].fileName);
		}
	}

	var movedBack:Bool = false;
	var selectedWeek:Bool = false;
	var stopspamming:Bool = false;

	function selectWeek()
	{
		if (!weekIsLocked(loadedWeeks[curWeek].fileName))
		{
			var songArray:Array<String> = [];
			var leWeek:Array<Dynamic> = loadedWeeks[curWeek].songs;
			for (i in 0...leWeek.length)
			{
				songArray.push(leWeek[i][0]);
			}

			try
			{
				PlayState.storyPlaylist = songArray;
				PlayState.isStoryMode = true;
				PlayState.seenCutscene = false;
				selectedWeek = true;

				var diffic = Difficulty.getFilePath(curDifficulty);
				if (diffic == null)
					diffic = '';

				PlayState.storyDifficulty = curDifficulty;

				Song.loadFromJson(PlayState.storyPlaylist[0].toLowerCase() + diffic, PlayState.storyPlaylist[0].toLowerCase());
				PlayState.campaignScore = 0;
				PlayState.campaignMisses = 0;
				PlayState.campaignFlawlesss = 0;
				PlayState.campaignSicks = 0;
				PlayState.campaignGoods = 0;
				PlayState.campaignBads = 0;
				PlayState.campaignShits = 0;
				PlayState.campaignMaxCombo = 0;
				PlayState.campaignTotalNotes = 0;
				PlayState.campaignSongsPlayed = [];
				PlayState.campaignAccuracySum = 0;
				PlayState.campaignSongsCount = 0;
			}
			catch (e:Dynamic)
			{
				trace('ERROR! $e');
				return;
			}

			if (stopspamming == false)
			{
				FlxG.sound.play(Paths.sound('confirmMenu'));
				FlxG.camera.flash(ClientPrefs.data.flashing ? 0xFFE699FF : 0x33E699FF, 0.45);
				stopspamming = true;
			}

			var directory = StageData.forceNextDirectory;
			LoadingState.loadNextDirectory();
			StageData.forceNextDirectory = directory;
			@:privateAccess
			if (PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			{
				trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
				Paths.freeGraphicsFromMemory();
			}
			LoadingState.prepareToSong();
			new FlxTimer().start(1, function(tmr:FlxTimer)
			{
				#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
				LoadingState.returnState = new StoryMenuState();
				LoadingState.loadAndSwitchState(new PlayState(), true);
				FreeplayState.destroyFreeplayVocals();
			}); #if (MODS_ALLOWED && DISCORD_ALLOWED) DiscordClient.loadModRPC(); #end
		}
		else
			FlxG.sound.play(Paths.sound('cancelMenu'));
	}

	function changeDifficulty(change:Int = 0):Void
	{
		curDifficulty += change;

		if (curDifficulty < 0)
			curDifficulty = Difficulty.list.length - 1;
		if (curDifficulty >= Difficulty.list.length)
			curDifficulty = 0;

		WeekData.setDirectoryFromWeek(loadedWeeks[curWeek]);

		var diff:String = Difficulty.getString(curDifficulty, false);
		var newImage:FlxGraphic = Paths.image('menudifficulties/' + Paths.formatToSongPath(diff));

		if (newImage != null && sprDifficulty.graphic != newImage)
		{
			sprDifficulty.loadGraphic(newImage);
			sprDifficulty.x = safeX(safeWidth() - sprDifficulty.width - 140);
			sprDifficulty.y = 10;
			sprDifficulty.alpha = 0;

			FlxTween.cancelTweensOf(sprDifficulty);
			FlxTween.tween(sprDifficulty, {y: 16, alpha: 1}, 0.08);
		}
		lastDifficultyName = diff;

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}

	var lerpScore:Int = 49324858;
	var intendedScore:Int = 0;

	function changeWeek(change:Int = 0, animateSlide:Bool = true):Void
	{
		curWeek += change;

		if (curWeek >= loadedWeeks.length)
			curWeek = 0;
		if (curWeek < 0)
			curWeek = loadedWeeks.length - 1;

		var leWeek:WeekData = loadedWeeks[curWeek];
		WeekData.setDirectoryFromWeek(leWeek);

		var storyWeekIndex:Int = WeekData.getWeekIndex(leWeek.fileName);
		PlayState.storyWeek = storyWeekIndex >= 0 ? storyWeekIndex : curWeek;

		Difficulty.loadFromWeek();
		difficultySelectors.visible = true;

		if (Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(Difficulty.getDefault())));
		else
			curDifficulty = 0;

		var newPos:Int = Difficulty.list.indexOf(lastDifficultyName);
		if (newPos > -1)
		{
			curDifficulty = newPos;
		}

		applyWeekVisuals(leWeek, change, animateSlide);
		updateText();
	}

	function applyWeekVisuals(leWeek:WeekData, direction:Int, animateSlide:Bool):Void
	{
		if (bgTween != null)
			bgTween.cancel();
		if (bgIncomingTween != null)
			bgIncomingTween.cancel();
		if (logoTween != null)
			logoTween.cancel();
		if (logoIncomingTween != null)
			logoIncomingTween.cancel();

		if (!animateSlide || direction == 0)
		{
			loadBackgroundForWeek(bgSprite, leWeek);
			bgSprite.x = 0;
			bgIncomingSprite.visible = false;

			loadLogoForWeek(logoSprite, leWeek);
			positionLogoAt(logoSprite, 0);
			logoIncomingSprite.visible = false;
			isTransitioningWeek = false;
			return;
		}

		var dirSign:Float = direction > 0 ? 1.0 : -1.0;
		isTransitioningWeek = true;

		loadBackgroundForWeek(bgIncomingSprite, leWeek);
		bgIncomingSprite.x = dirSign * FlxG.width;
		bgIncomingSprite.visible = true;

		loadLogoForWeek(logoIncomingSprite, leWeek);
		positionLogoAt(logoIncomingSprite, dirSign * FlxG.width);

		var logoTargetX:Float = (FlxG.width - logoIncomingSprite.width) * 0.5;
		var logoExitX:Float = (FlxG.width - logoSprite.width) * 0.5 - dirSign * FlxG.width;

		bgTween = FlxTween.tween(bgSprite, {x: -dirSign * FlxG.width}, 0.28, {
			ease: FlxEase.quartOut,
			onComplete: function(_)
			{
				loadBackgroundForWeek(bgSprite, leWeek);
				bgSprite.x = 0;
				bgIncomingSprite.visible = false;
				isTransitioningWeek = false;
			}
		});

		bgIncomingTween = FlxTween.tween(bgIncomingSprite, {x: 0}, 0.28, {
			ease: FlxEase.quartOut
		});

		if (logoSprite.visible)
		{
			logoTween = FlxTween.tween(logoSprite, {x: logoExitX}, 0.28, {
				ease: FlxEase.quartOut,
				onComplete: function(_)
				{
					loadLogoForWeek(logoSprite, leWeek);
					positionLogoAt(logoSprite, 0);
				}
			});
		}
		else
		{
			loadLogoForWeek(logoSprite, leWeek);
			positionLogoAt(logoSprite, 0);
		}

		if (logoIncomingSprite.visible)
		{
			logoIncomingTween = FlxTween.tween(logoIncomingSprite, {x: logoTargetX}, 0.28, {
				ease: FlxEase.quartOut
			});
		}
	}

	function weekIsLocked(name:String):Bool
	{
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		if (leWeek == null)
			return true;
		return (!leWeek.startUnlocked
			&& leWeek.weekBefore.length > 0
			&& (!weekCompleted.exists(leWeek.weekBefore) || !weekCompleted.get(leWeek.weekBefore)));
	}

	function getTouchWeekAt(x:Float, y:Float):Int
	{
		if (grpWeekText == null)
			return TouchScrollHandler.NO_TARGET;
		for (index => item in grpWeekText.members)
			if (item != null && x >= 0 && x <= FlxG.width
				&& y >= item.y - 18 && y <= item.y + Math.max(item.height, 68) + 18)
				return index;
		return TouchScrollHandler.NO_TARGET;
	}

	function getTouchStoryTargetAt(x:Float, y:Float):Int
	{
		if (difficultySelectors != null && difficultySelectors.visible)
		{
			if (leftArrow != null && x >= leftArrow.x && x <= leftArrow.x + leftArrow.width && y >= leftArrow.y && y <= leftArrow.y + leftArrow.height)
				return TOUCH_DIFFICULTY_LEFT;
			if (rightArrow != null && x >= rightArrow.x && x <= rightArrow.x + rightArrow.width && y >= rightArrow.y && y <= rightArrow.y + rightArrow.height)
				return TOUCH_DIFFICULTY_RIGHT;
		}
		return getTouchWeekAt(x, y);
	}

	function updateText()
	{
		var leWeek:WeekData = loadedWeeks[curWeek];
		var leName:String = Language.getPhrase('states.story_menu.weeks.${leWeek.fileName}.name',
			Language.getPhrase('storyname_${leWeek.fileName}', leWeek.storyName));
		txtWeekTitle.text = leName.toUpperCase();
		txtWeekTitle.x = safeX(12);

		var stringThing:Array<String> = [];
		for (i in 0...leWeek.songs.length)
		{
			stringThing.push(leWeek.songs[i][0]);
		}

		txtTracklist.text = "TRACKS:\n";
		for (i in 0...stringThing.length)
		{
			txtTracklist.text += stringThing[i].toUpperCase() + '\n';
		}
		txtTracklist.x = safeX(12);

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}
}
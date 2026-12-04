package states;

import backend.AssetLoader;
import backend.ClientPrefs;
import flixel.input.keyboard.FlxKey;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup;
import flixel.input.gamepad.FlxGamepad;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import objects.VideoSprite;
import openfl.utils.AssetType;
import shaders.ColorSwap;
import states.StoryMenuState;
import states.MainMenuStateSelector;
#if mobile
import mobile.backend.TouchUtil;
#end

typedef TitleData =
{
	public var titlex:Float;
	public var titley:Float;
	public var startx:Float;
	public var starty:Float;
	public var gfx:Float;
	public var gfy:Float;
	public var backgroundSprite:String;
	public var bpm:Float;

	@:optional public var animation:String;
	@:optional public var dance_left:Array<Int>;
	@:optional public var dance_right:Array<Int>;
	@:optional public var idle:Bool;
}

class TitleState extends MusicBeatState
{
	public static var muteKeys:Array<FlxKey> = [FlxKey.ZERO];
	public static var volumeDownKeys:Array<FlxKey> = [FlxKey.NUMPADMINUS, FlxKey.MINUS];
	public static var volumeUpKeys:Array<FlxKey> = [FlxKey.NUMPADPLUS, FlxKey.PLUS];

	public static var initialized:Bool = false;
	public static var introVideoPlayed:Bool = false;
	static var loadedModContext:String = null;

	public var forceShowIntro:Bool = false;

	public var credGroup:FlxGroup = new FlxGroup();
	public var textGroup:FlxGroup = new FlxGroup();
	public var blackScreen:FlxSprite;
	public var credTextShit:Alphabet;
	public var ngSpr:FlxSprite;

	public var titleTextColors:Array<FlxColor> = [0xFF33FFFF, 0xFF3333CC];
	public var titleTextAlphas:Array<Float> = [1, .64];

	public var curWacky:Array<String> = [];

	public var wackyImage:FlxSprite;

	#if TITLE_SCREEN_EASTER_EGG
	public final easterEggKeys:Array<String> = ['SHADOW', 'RIVEREN', 'BBPANZU', 'PESSY'];
	public final allowedKeys:String = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
	public var easterEggKeysBuffer:String = '';
	#end

	public var showingIntro:Bool = false;
	public var introFinished:Bool = false;
	public var skipTimer:Float = 0;
	public var canSkip:Bool = true;
	var introVideo:VideoSprite;
	var waitingForIntroVideo:Bool = false;

	// مسارات أصول شاشة العنوان الخاصة بـ Pibby Corrupted
	static inline final INTERFERENCE_ATLAS:String = 'menus/titlescreen/menuInterference';
	static inline final LOGO_ATLAS:String = 'menus/titlescreen/logobumpin';

	override public function create():Void
	{
		#if MODS_ALLOWED
		Mods.loadTopMod();
		var modContext:String = Mods.currentModDirectory + '|' + Mods.getGlobalMods().join('|');
		if (loadedModContext != modContext)
		{
			loadedModContext = modContext;
			initialized = false;
			introVideoPlayed = false;
			if (FlxG.sound.music != null)
				FlxG.sound.music.stop();
		}
		#end

		Paths.clearStoredMemory();
		super.create();
		Paths.clearUnusedMemory();

		if (!initialized)
		{
			ClientPrefs.loadPrefs();
			Language.reloadPhrases();
			shaders.ColorblindFilter.UpdateColors();
		}

		if (FlxG.save.data.introFinished == null)
			FlxG.save.data.introFinished = false;

		#if CHECK_FOR_UPDATES
		if (ClientPrefs.data.checkForUpdates)
		{
			try
			{
				var updateVersion = CoolUtil.checkForUpdates();
			}
			catch (e:Dynamic)
			{
				trace('Error checking for updates: ' + e);
			}
		}
		#end

		curWacky = FlxG.random.getObject(getIntroTextShit());

		if (!initialized || forceShowIntro)
		{
			if (FlxG.save.data != null && Reflect.hasField(FlxG.save.data, 'fullscreen'))
				backend.WindowMode.applyFullscreenPreference(Reflect.field(FlxG.save.data, 'fullscreen') == true);
			else
				backend.WindowMode.markFullscreenPreferenceReady();
			persistentUpdate = true;
			persistentDraw = true;
			if (!initialized)
				MobileData.init();
		}

		if (FlxG.save.data.weekCompleted != null)
		{
			StoryMenuState.weekCompleted = FlxG.save.data.weekCompleted;
		}

		FlxG.mouse.visible = false;

		#if FREEPLAY
		MusicBeatState.switchState(FreeplayStateSelector.create());
		#elseif CHARTING
		MusicBeatState.switchState(backend.ScriptableState.tryCreate('ChartingState', new ChartingState()));
		#else
		if (FlxG.save.data.flashing == null && !FlashingState.leftState)
		{
			controls.isInSubstate = false;
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
			MusicBeatState.switchState(backend.ScriptableState.tryCreate('FlashingState', new FlashingState()));
		}
		else
		{
			startIntroAfterVideoGate();
		}
		#end
	}

	function startIntroAfterVideoGate():Void
	{
		#if VIDEOS_ALLOWED
		if (shouldPlayIntroVideo())
		{
			playIntroVideo();
			return;
		}
		#end

		startIntro();
	}

	#if VIDEOS_ALLOWED
	function shouldPlayIntroVideo():Bool
	{
		return ClientPrefs.data.titleIntroVideo && !introVideoPlayed && AssetLoader.exists(Paths.video('intro'), AssetType.BINARY);
	}

	function playIntroVideo():Void
	{
		introVideoPlayed = true;
		waitingForIntroVideo = true;
		persistentUpdate = true;
		FlxG.camera.bgColor = FlxColor.BLACK;

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		introVideo = new VideoSprite(Paths.video('intro'), false, true, false);
		introVideo.finishCallback = finishIntroVideo;
		introVideo.onSkip = finishIntroVideo;
		add(introVideo);
		introVideo.play();
	}

	function finishIntroVideo():Void
	{
		if (!waitingForIntroVideo)
			return;

		waitingForIntroVideo = false;
		var video:VideoSprite = introVideo;
		introVideo = null;
		if (video != null)
		{
			remove(video, false);
		}
		startIntro();
	}
	#end

	var interferenceBg:FlxSprite;
	var logoBl:FlxSprite;
	var gfDance:FlxSprite;
	var danceLeft:Bool = false;
	var titleText:FlxSprite;
	var swagShader:ColorSwap = null;

	function startIntro()
	{
		persistentUpdate = true;

		if (!initialized && FlxG.sound.music == null)
		{
			FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
			FlxG.sound.music.fadeIn(4, 0, 0.7);
		}
		else if (!initialized && FlxG.sound.music != null)
		{
			FlxG.sound.music.stop();
			FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
			FlxG.sound.music.fadeIn(4, 0, 0.7);
		}

		loadJsonData();
		#if TITLE_SCREEN_EASTER_EGG easterEggData(); #end
		Conductor.bpm = musicBPM;

		// الخلفية المتحركة للتشويش (menuInterference -> thing) مغطية كامل الشاشة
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
		interferenceBg.antialiasing = ClientPrefs.data.antialiasing;

		// شعار PIBBY CORRUPTED (logobumpin -> logo bumpin) بنفس حجم وموضع الصورة تماماً
		logoBl = new FlxSprite(0, 0);
		logoBl.frames = Paths.getSparrowAtlas(LOGO_ATLAS);
		logoBl.antialiasing = ClientPrefs.data.antialiasing;
		if (logoBl.frames != null)
		{
			logoBl.animation.addByPrefix('bump', 'logo bumpin', 24, false);
			logoBl.animation.play('bump');
		}
		logoBl.setGraphicSize(Std.int(logoBl.width * 0.78));
		logoBl.updateHitbox();
		logoBl.screenCenter(X);
		logoBl.y = (FlxG.height - logoBl.height) * 0.30;

		// إبقاء gfDance مخفياً لاستبدال قوائم FNF بالكامل بواجهة Pibby Corrupted
		gfDance = new FlxSprite(gfPosition.x, gfPosition.y);
		gfDance.visible = false;
		gfDance.active = false;

		if (ClientPrefs.data.shaders)
		{
			swagShader = new ColorSwap();
			logoBl.shader = swagShader.shader;
			interferenceBg.shader = swagShader.shader;
		}

		var animFrames:Array<FlxFrame> = [];
		titleText = new FlxSprite(0, 0);
		titleText.frames = Paths.getSparrowAtlas('titleEnter');
		if (titleText.frames != null)
		{
			@:privateAccess
			{
				titleText.animation.findByPrefix(animFrames, "ENTER IDLE");
				titleText.animation.findByPrefix(animFrames, "ENTER FREEZE");
			}

			if (newTitle = animFrames.length > 0)
			{
				titleText.animation.addByPrefix('idle', "ENTER IDLE", 24);
				titleText.animation.addByPrefix('press', ClientPrefs.data.flashing ? "ENTER PRESSED" : "ENTER FREEZE", 24);
			}
			else
			{
				titleText.animation.addByPrefix('idle', "Press Enter to Begin", 24);
				titleText.animation.addByPrefix('press', "ENTER PRESSED", 24);
			}
			titleText.animation.play('idle');
		}
		else
		{
			titleText.makeGraphic(1, 1, FlxColor.TRANSPARENT);
		}
		titleText.updateHitbox();
		titleText.screenCenter(X);
		titleText.y = FlxG.height - titleText.height - 42;
		titleText.antialiasing = ClientPrefs.data.antialiasing;

		blackScreen = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		blackScreen.scale.set(FlxG.width, FlxG.height);
		blackScreen.updateHitbox();
		credGroup.add(blackScreen);

		credTextShit = new Alphabet(0, 0, "", true);
		credTextShit.screenCenter();
		credTextShit.visible = false;

		var newgroundsLogo:FlxGraphic = Paths.image('newgrounds_logo');
		ngSpr = new FlxSprite(0, FlxG.height * 0.52);
		if (newgroundsLogo != null)
			ngSpr.loadGraphic(newgroundsLogo);
		else
		{
			trace('[WARN] Missing newgrounds_logo; continuing title intro without it.');
			ngSpr.makeGraphic(1, 1, FlxColor.TRANSPARENT);
		}
		ngSpr.visible = false;
		ngSpr.setGraphicSize(Std.int(ngSpr.width * 0.8));
		ngSpr.updateHitbox();
		ngSpr.screenCenter(X);
		ngSpr.antialiasing = ClientPrefs.data.antialiasing;

		add(interferenceBg);
		add(gfDance);
		add(logoBl);
		add(titleText);
		add(credGroup);
		add(ngSpr);

		if (initialized && !forceShowIntro)
			skipIntro();
		else
		{
			initialized = true;
			forceShowIntro = false;
		}
	}

	// JSON data
	var characterImage:String = 'gfDanceTitle';
	var animationName:String = 'gfDance';

	var gfPosition:FlxPoint = FlxPoint.get(512, 40);
	var logoPosition:FlxPoint = FlxPoint.get(-150, -100);
	var enterPosition:FlxPoint = FlxPoint.get(100, 576);

	var useIdle:Bool = false;
	var musicBPM:Float = 102;
	var danceLeftFrames:Array<Int> = [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29];
	var danceRightFrames:Array<Int> = [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];

	function loadJsonData()
	{
		if (Paths.fileExists('images/gfDanceTitle.json', TEXT))
		{
			var titleRaw:String = Paths.getTextFromFile('images/gfDanceTitle.json');
			if (titleRaw != null)
				titleRaw = StringTools.trim(titleRaw);
			if (titleRaw != null && titleRaw.length > 0)
			{
				try
				{
					var titleJSON:TitleData = jsonmod.Json.parse(titleRaw);
					if (titleJSON.bpm > 0)
						musicBPM = titleJSON.bpm;
				}
				catch (e:Dynamic)
				{
					trace('[WARN] Title JSON might be broken, using default values: $e');
				}
			}
		}
	}

	function easterEggData() {}

	function getIntroTextShit():Array<Array<String>>
	{
		#if TRANSLATIONS_ALLOWED
		var localizedIntros:Array<Array<String>> = Language.getLocalizedIntroTexts();
		if (localizedIntros != null && localizedIntros.length > 0)
		{
			return localizedIntros;
		}
		#end

		var firstArray:Array<String> = [];
		#if MODS_ALLOWED
		firstArray = Mods.mergeAllTextsNamed('data/introText.txt');
		#end
		if (firstArray == null || firstArray.length == 0)
		{
			var fullText:String = AssetLoader.loadText(Paths.txt('introText'));
			if (fullText != null && fullText.length > 0)
				firstArray = fullText.split('\n');
		}
		if (firstArray == null)
			firstArray = [];

		var swagGoodArray:Array<Array<String>> = [];

		for (i in firstArray)
		{
			if (i != null && StringTools.trim(i).length > 0)
				swagGoodArray.push(i.split('--'));
		}

		if (swagGoodArray.length == 0)
			swagGoodArray.push(['PIBBY', 'CORRUPTED']);

		return swagGoodArray;
	}

	var transitioning:Bool = false;

	private static var playJingle:Bool = false;

	var newTitle:Bool = false;
	var titleTimer:Float = 0;

	override function update(elapsed:Float)
	{
		#if android
		if (FlxG.android.justReleased.BACK && !transitioning)
		{
			AndroidTools.finishActivity();
			return;
		}
		#end

		#if VIDEOS_ALLOWED
		if (waitingForIntroVideo)
		{
			if (FlxG.keys.justPressed.ENTER && introVideo != null)
			{
				introVideo.skipFromPause();
				return;
			}
			super.update(elapsed);
			return;
		}
		#end

		if (!showingIntro)
		{
			if (FlxG.sound.music != null)
				Conductor.songPosition = FlxG.sound.music.time;

			var pressedEnter:Bool = FlxG.keys.justPressed.ENTER || controls.ACCEPT;
			#if mobile
			pressedEnter = pressedEnter || TouchUtil.justPressed;
			#end

			var gamepad:FlxGamepad = FlxG.gamepads.lastActive;

			if (gamepad != null)
			{
				if (gamepad.justPressed.START)
					pressedEnter = true;

				#if switch
				if (gamepad.justPressed.B)
					pressedEnter = true;
				#end
			}

			if (newTitle)
			{
				titleTimer += FlxMath.bound(elapsed, 0, 1);
				if (titleTimer > 2)
					titleTimer -= 2;
			}

			if (initialized && !transitioning && skippedIntro)
			{
				if (newTitle && !pressedEnter)
				{
					var timer:Float = titleTimer;
					if (timer >= 1)
						timer = (-timer) + 2;

					timer = FlxEase.quadInOut(timer);

					titleText.color = FlxColor.interpolate(titleTextColors[0], titleTextColors[1], timer);
					titleText.alpha = FlxMath.lerp(titleTextAlphas[0], titleTextAlphas[1], timer);
				}

				if (pressedEnter)
				{
					titleText.color = FlxColor.WHITE;
					titleText.alpha = 1;

					if (titleText != null)
						titleText.animation.play('press');

					FlxG.camera.flash(ClientPrefs.data.flashing ? FlxColor.WHITE : 0x4CFFFFFF, 0.85);
					FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);

					transitioning = true;

					// نزول اللوكو للأسفل كحركة انتقالية نحو MainMenu كما في المود الأصلي
					if (logoBl != null)
					{
						FlxTween.cancelTweensOf(logoBl);
						FlxTween.tween(logoBl, {y: FlxG.height + 120}, 0.65, {ease: FlxEase.quartIn});
					}
					if (titleText != null)
					{
						FlxTween.cancelTweensOf(titleText);
						FlxTween.tween(titleText, {alpha: 0, y: FlxG.height + 50}, 0.4, {ease: FlxEase.quadIn});
					}

					new FlxTimer().start(0.85, function(tmr:FlxTimer)
					{
						MusicBeatState.switchState(MainMenuStateSelector.create());
						closedState = true;
					});
				}
			}

			if (initialized && pressedEnter && !skippedIntro)
			{
				skipIntro();
			}

			if (swagShader != null)
			{
				if (controls.UI_LEFT)
					swagShader.hue -= elapsed * 0.1;
				if (controls.UI_RIGHT)
					swagShader.hue += elapsed * 0.1;
			}
		}

		super.update(elapsed);
	}

	function createCoolText(textArray:Array<String>, ?offset:Float = 0)
	{
		for (i in 0...textArray.length)
		{
			var money:Alphabet = new Alphabet(0, 0, textArray[i], true);
			money.screenCenter(X);
			money.y += (i * 60) + 200 + offset;
			if (credGroup != null && textGroup != null)
			{
				credGroup.add(money);
				textGroup.add(money);
			}
		}
	}

	function addMoreText(text:String, ?offset:Float = 0)
	{
		if (textGroup != null && credGroup != null)
		{
			var coolText:Alphabet = new Alphabet(0, 0, text, true);
			coolText.screenCenter(X);
			coolText.y += (textGroup.length * 60) + 200 + offset;
			credGroup.add(coolText);
			textGroup.add(coolText);
		}
	}

	function deleteCoolText()
	{
		while (textGroup.members.length > 0)
		{
			credGroup.remove(textGroup.members[0], true);
			textGroup.remove(textGroup.members[0], true);
		}
	}

	private var sickBeats:Int = 0;

	public static var closedState:Bool = false;

	override function beatHit()
	{
		super.beatHit();

		if (logoBl != null && logoBl.animation != null && logoBl.animation.getByName('bump') != null)
			logoBl.animation.play('bump', true);

		if (!closedState && !showingIntro)
		{
			sickBeats++;
			switch (sickBeats)
			{
				case 1:
					FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
					FlxG.sound.music.fadeIn(4, 0, 0.7);
				case 2:
					createCoolText(['PIBBY'], -40);
				case 4:
					addMoreText('CORRUPTED', -40);
				case 5:
					deleteCoolText();
				case 6:
					createCoolText([
						Language.getPhrase('states.title.intro.not_associated', 'Not associated'),
						Language.getPhrase('states.title.intro.with', 'with')
					], -40);
				case 8:
					addMoreText(Language.getPhrase('states.title.intro.newgrounds', 'newgrounds'), -40);
					ngSpr.visible = true;
				case 9:
					deleteCoolText();
					ngSpr.visible = false;
				case 10:
					createCoolText([curWacky[0]]);
				case 12:
					addMoreText(curWacky[1]);
				case 13:
					deleteCoolText();
				case 14:
					addMoreText('Pibby');
				case 15:
					addMoreText('Corrupted');
				case 16:
					addMoreText('Mod');
				case 17:
					skipIntro();
			}
		}
	}

	var skippedIntro:Bool = false;
	var increaseVolume:Bool = false;

	function skipIntro():Void
	{
		if (!skippedIntro)
		{
			remove(ngSpr);
			remove(credGroup);
			FlxG.camera.flash(FlxColor.WHITE, 2);
			skippedIntro = true;
		}
	}

	override function destroy()
	{
		#if VIDEOS_ALLOWED
		if (introVideo != null)
		{
			var video:VideoSprite = introVideo;
			introVideo = null;
			waitingForIntroVideo = false;
			remove(video, true);
			video.destroy();
		}
		#end
		super.destroy();
	}
}
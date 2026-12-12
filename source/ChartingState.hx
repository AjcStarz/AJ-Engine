package;

import Conductor.BPMChangeEvent;
import Section.SwagSection;
import Song.SwagSong;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.ui.FlxInputText;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUICheckBox;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUIInputText;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUITabMenu;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxGroup;
import flixel.input.keyboard.FlxKey;
import flixel.math.FlxMath;
import flixel.system.FlxSound;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;
import haxe.Json;
import haxe.io.Bytes;
import lime.media.AudioBuffer;
import openfl.display.BitmapData;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.geom.Rectangle;
import openfl.net.FileReference;

using StringTools;

class ChartingState extends MusicBeatState
{
	var _file:FileReference;

	var UI_box:FlxUITabMenu;

	var curSection:Int = 0;
	public static var lastSection:Int = 0;

	var bpmTxt:FlxText;
	var helpTxt:FlxText;

	var strumLine:FlxSprite;
	var GRID_SIZE:Int = 40;
	var GRID_X:Int = 140;

	var dummyArrow:FlxSprite;

	var curRenderedNotes:FlxTypedGroup<Note>;
	var curRenderedSustains:FlxTypedGroup<FlxSprite>;
	var curRenderedEvents:FlxTypedGroup<FlxSprite>;
	var ghostNotes:FlxTypedGroup<Note>;
	var ghostSustains:FlxTypedGroup<FlxSprite>;

	var gridBG:FlxSprite;
	var eventGridBG:FlxSprite;
	var prevGridBG:FlxSprite;
	var nextGridBG:FlxSprite;
	var waveformSprite:FlxSprite;

	var _song:SwagSong;

	var typingShit:FlxInputText;
	var eventNameInput:FlxUIInputText;
	var eventVal1Input:FlxUIInputText;
	var eventVal2Input:FlxUIInputText;

	var curSelectedNote:Array<Dynamic>;
	var curSelectedEvent:Array<Dynamic>;

	var tempBpm:Int = 0;

	var vocals:FlxSound;

	var leftIcon:HealthIcon;
	var rightIcon:HealthIcon;

	var playHitsounds:Bool = false;
	var playMetronome:Bool = false;
	var showWaveformInst:Bool = true;
	var showWaveformVocals:Bool = true;

	var lastHitStep:Int = -1;
	var lastMetroBeat:Int = -1;
	var lastDrawnSection:Int = -1;

	var undoStack:Array<String> = new Array<String>();
	var redoStack:Array<String> = new Array<String>();

	override function create()
	{
		curSection = lastSection;

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.scrollFactor.set();
		bg.color = 0xFF1E1E24;
		add(bg);

		prevGridBG = FlxGridOverlay.create(GRID_SIZE, GRID_SIZE, GRID_SIZE * 8, GRID_SIZE * 16, true, 0xFF2A2A32, 0xFF222229);
		prevGridBG.x = GRID_X;
		prevGridBG.y = -GRID_SIZE * 16;
		prevGridBG.alpha = 0.45;
		add(prevGridBG);

		eventGridBG = FlxGridOverlay.create(GRID_SIZE, GRID_SIZE, GRID_SIZE, GRID_SIZE * 16, true, 0xFF3A2E4C, 0xFF2D233B);
		eventGridBG.x = GRID_X - GRID_SIZE;
		add(eventGridBG);

		gridBG = FlxGridOverlay.create(GRID_SIZE, GRID_SIZE, GRID_SIZE * 8, GRID_SIZE * 16, true, 0xFFE6E6EA, 0xFFD4D4DC);
		gridBG.x = GRID_X;
		add(gridBG);

		nextGridBG = FlxGridOverlay.create(GRID_SIZE, GRID_SIZE, GRID_SIZE * 8, GRID_SIZE * 16, true, 0xFF2A2A32, 0xFF222229);
		nextGridBG.x = GRID_X;
		nextGridBG.y = GRID_SIZE * 16;
		nextGridBG.alpha = 0.45;
		add(nextGridBG);

		waveformSprite = new FlxSprite(GRID_X, 0).makeGraphic(GRID_SIZE * 8, GRID_SIZE * 16, FlxColor.TRANSPARENT);
		add(waveformSprite);

		var eventDivider:FlxSprite = new FlxSprite(GRID_X).makeGraphic(3, GRID_SIZE * 16, 0xFF9B59B6);
		add(eventDivider);

		var gridBlackLine:FlxSprite = new FlxSprite(GRID_X + gridBG.width / 2).makeGraphic(3, Std.int(gridBG.height * 3), FlxColor.BLACK);
		gridBlackLine.y = -GRID_SIZE * 16;
		add(gridBlackLine);

		for (i in 1...16)
		{
			var lineHeight:Int = (i % 4 == 0) ? 3 : 1;
			var lineColor:FlxColor = (i % 4 == 0) ? 0xFF000000 : 0x55000000;
			var beatLine:FlxSprite = new FlxSprite(GRID_X - GRID_SIZE, i * GRID_SIZE).makeGraphic(GRID_SIZE * 9, lineHeight, lineColor);
			add(beatLine);
		}

		ghostSustains = new FlxTypedGroup<FlxSprite>();
		ghostNotes = new FlxTypedGroup<Note>();
		curRenderedSustains = new FlxTypedGroup<FlxSprite>();
		curRenderedNotes = new FlxTypedGroup<Note>();
		curRenderedEvents = new FlxTypedGroup<FlxSprite>();

		if (PlayState.SONG != null)
		{
			_song = PlayState.SONG;
			if (_song.events == null)
				_song.events = new Array<Dynamic>();
		}
		else
		{
			_song = {
				song: 'Test',
				notes: new Array<SwagSection>(),
				events: new Array<Dynamic>(),
				bpm: 150,
				needsVoices: true,
				player1: 'bf',
				player2: 'dad',
				stage: 'stage',
				gfVersion: 'gf',
				speed: 1,
				validScore: false
			};
		}

		FlxG.mouse.visible = true;
		FlxG.save.bind('funkin', 'ninjamuffin99');

		var evtLabel:FlxText = new FlxText(GRID_X - GRID_SIZE, -28, GRID_SIZE, "EVT", 12);
		evtLabel.setFormat(Paths.font("vcr.ttf"), 12, 0xFFD291FF, CENTER);
		add(evtLabel);

		leftIcon = new HealthIcon(_song.player1);
		rightIcon = new HealthIcon(_song.player2);
		leftIcon.scrollFactor.set(1, 1);
		rightIcon.scrollFactor.set(1, 1);

		leftIcon.setGraphicSize(0, 45);
		rightIcon.setGraphicSize(0, 45);

		add(leftIcon);
		add(rightIcon);

		leftIcon.setPosition(GRID_X + 10, -100);
		rightIcon.setPosition(GRID_X + (gridBG.width / 2) + 10, -100);

		tempBpm = _song.bpm;

		if (_song.notes.length == 0)
			addSection();

		loadSong(_song.song);
		Conductor.changeBPM(_song.bpm);
		Conductor.mapBPMChanges(_song);

		updateGrid();

		strumLine = new FlxSprite(GRID_X - GRID_SIZE, 50).makeGraphic(GRID_SIZE * 9, 4, 0xFF00FF66);
		add(strumLine);

		dummyArrow = new FlxSprite(GRID_X, 0).makeGraphic(GRID_SIZE, GRID_SIZE, 0x6600FF66);
		add(dummyArrow);

		var tabs = [
			{name: "Song", label: 'Song'},
			{name: "Section", label: 'Section'},
			{name: "Note", label: 'Note'},
			{name: "Events", label: 'Events'},
			{name: "Assets", label: 'Assets'}
		];

		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.resize(460, 380);
		UI_box.x = FlxG.width - 490;
		UI_box.y = 20;
		UI_box.scrollFactor.set();
		add(UI_box);

		bpmTxt = new FlxText(UI_box.x, UI_box.y + UI_box.height + 15, 460, "", 16);
		bpmTxt.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		bpmTxt.scrollFactor.set();
		add(bpmTxt);

		helpTxt = new FlxText(UI_box.x, bpmTxt.y + 75, 460,
			"Left Column (Purple): Click to Add/Remove Events\n"
			+ "1-8: Place Note | Ctrl+Z / Ctrl+Y: Undo / Redo\n"
			+ "Q / E: Sustain Length | Shift: Free Snap\n"
			+ "Space: Play/Pause | Enter: Test Song", 14);
		helpTxt.setFormat(Paths.font("vcr.ttf"), 14, 0xFFCCCCCC, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		helpTxt.scrollFactor.set();
		add(helpTxt);

		addSongUI();
		addSectionUI();
		addNoteUI();
		addEventsUI();
		addAssetsUI();

		add(ghostSustains);
		add(ghostNotes);
		add(curRenderedSustains);
		add(curRenderedNotes);
		add(curRenderedEvents);

		changeSection();
		super.create();
	}

	function pushUndo():Void
	{
		undoStack.push(Json.stringify(_song));
		if (undoStack.length > 40)
			undoStack.shift();
		redoStack = new Array<String>();
	}

	function performUndo():Void
	{
		if (undoStack.length == 0)
			return;

		redoStack.push(Json.stringify(_song));
		var prevJson:String = undoStack.pop();
		_song = cast Json.parse(prevJson);
		if (_song.events == null)
			_song.events = new Array<Dynamic>();
		if (curSection >= _song.notes.length)
			curSection = _song.notes.length - 1;
		lastDrawnSection = -1;
		updateGrid();
		updateSectionUI();
	}

	function performRedo():Void
	{
		if (redoStack.length == 0)
			return;

		undoStack.push(Json.stringify(_song));
		var nextJson:String = redoStack.pop();
		_song = cast Json.parse(nextJson);
		if (_song.events == null)
			_song.events = new Array<Dynamic>();
		if (curSection >= _song.notes.length)
			curSection = _song.notes.length - 1;
		lastDrawnSection = -1;
		updateGrid();
		updateSectionUI();
	}

	function addSongUI():Void
	{
		var UI_songTitle = new FlxUIInputText(10, 10, 110, _song.song, 8);
		typingShit = UI_songTitle;

		var check_voices = new FlxUICheckBox(10, 35, null, null, "Has voice track", 110);
		check_voices.checked = _song.needsVoices;
		check_voices.callback = function()
		{
			_song.needsVoices = check_voices.checked;
		};

		var check_mute_inst = new FlxUICheckBox(10, 130, null, null, "Mute Instrumental", 120);
		check_mute_inst.checked = false;
		check_mute_inst.callback = function()
		{
			FlxG.sound.music.volume = check_mute_inst.checked ? 0 : 1;
		};

		var check_hitsounds = new FlxUICheckBox(10, 160, null, null, "Hitsounds", 100);
		check_hitsounds.checked = playHitsounds;
		check_hitsounds.callback = function()
		{
			playHitsounds = check_hitsounds.checked;
		};

		var check_metronome = new FlxUICheckBox(160, 160, null, null, "Metronome", 100);
		check_metronome.checked = playMetronome;
		check_metronome.callback = function()
		{
			playMetronome = check_metronome.checked;
		};

		var check_waveInst = new FlxUICheckBox(10, 190, null, null, "Inst Waveform", 120);
		check_waveInst.checked = showWaveformInst;
		check_waveInst.callback = function()
		{
			showWaveformInst = check_waveInst.checked;
			lastDrawnSection = -1;
			updateWaveform();
		};

		var check_waveVocals = new FlxUICheckBox(160, 190, null, null, "Vocal Waveform", 120);
		check_waveVocals.checked = showWaveformVocals;
		check_waveVocals.callback = function()
		{
			showWaveformVocals = check_waveVocals.checked;
			lastDrawnSection = -1;
			updateWaveform();
		};

		var saveButton:FlxButton = new FlxButton(140, 8, "Save", function()
		{
			saveLevel();
		});

		var reloadSong:FlxButton = new FlxButton(saveButton.x + saveButton.width + 10, saveButton.y, "Reload Audio", function()
		{
			loadSong(_song.song);
			lastDrawnSection = -1;
			updateWaveform();
		});

		var reloadSongJson:FlxButton = new FlxButton(reloadSong.x, saveButton.y + 28, "Reload JSON", function()
		{
			loadJson(_song.song.toLowerCase());
		});
		var loadAutosaveBtn:FlxButton = new FlxButton(reloadSongJson.x, reloadSongJson.y + 28, 'Load Autosave', loadAutosave);

		var stepperSpeed:FlxUINumericStepper = new FlxUINumericStepper(10, 95, 0.1, 1, 0.1, 10, 1);
		stepperSpeed.value = _song.speed;
		stepperSpeed.name = 'song_speed';

		var stepperBPM:FlxUINumericStepper = new FlxUINumericStepper(10, 70, 1, 1, 1, 339, 0);
		stepperBPM.value = Conductor.bpm;
		stepperBPM.name = 'song_bpm';

		var speedLabel = new FlxText(75, 95, 80, 'Song speed');
		var bpmLabel = new FlxText(75, 70, 64, 'BPM');

		var tab_group_song = new FlxUI(null, UI_box);
		tab_group_song.name = "Song";
		tab_group_song.add(UI_songTitle);
		tab_group_song.add(check_voices);
		tab_group_song.add(check_mute_inst);
		tab_group_song.add(check_hitsounds);
		tab_group_song.add(check_metronome);
		tab_group_song.add(check_waveInst);
		tab_group_song.add(check_waveVocals);
		tab_group_song.add(saveButton);
		tab_group_song.add(reloadSong);
		tab_group_song.add(reloadSongJson);
		tab_group_song.add(loadAutosaveBtn);
		tab_group_song.add(stepperBPM);
		tab_group_song.add(stepperSpeed);
		tab_group_song.add(speedLabel);
		tab_group_song.add(bpmLabel);

		UI_box.addGroup(tab_group_song);
		FlxG.camera.follow(strumLine);
	}

	function addAssetsUI()
	{
		var tab_group_assets = new FlxUI(null, UI_box);
		tab_group_assets.name = "Assets";

		var characters:Array<String> = CoolUtil.coolTextFile(Paths.txt('characterList'));
		var gfVersions:Array<String> = CoolUtil.coolTextFile(Paths.txt('gfVersionList'));
		var stages:Array<String> = CoolUtil.coolTextFile(Paths.txt('stageList'));

		var player1DropDown = new FlxUIDropDownMenu(10, 30, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(character:String)
		{
			_song.player1 = characters[Std.parseInt(character)];
			updateHeads();
		});
		player1DropDown.selectedLabel = _song.player1;

		var player2DropDown = new FlxUIDropDownMenu(180, 30, FlxUIDropDownMenu.makeStrIdLabelArray(characters, true), function(character:String)
		{
			_song.player2 = characters[Std.parseInt(character)];
			updateHeads();
		});
		player2DropDown.selectedLabel = _song.player2;

		var gfVersionDropDown = new FlxUIDropDownMenu(10, 85, FlxUIDropDownMenu.makeStrIdLabelArray(gfVersions, true), function(gfVersion:String)
		{
			_song.gfVersion = gfVersions[Std.parseInt(gfVersion)];
		});
		gfVersionDropDown.selectedLabel = _song.gfVersion;

		var stageDropDown = new FlxUIDropDownMenu(180, 85, FlxUIDropDownMenu.makeStrIdLabelArray(stages, true), function(stage:String)
		{
			_song.stage = stages[Std.parseInt(stage)];
		});
		stageDropDown.selectedLabel = _song.stage;

		tab_group_assets.add(new FlxText(10, 10, 64, 'Player'));
		tab_group_assets.add(new FlxText(180, 10, 64, 'Opponent'));
		tab_group_assets.add(new FlxText(10, 65, 64, 'Girlfriend'));
		tab_group_assets.add(new FlxText(180, 65, 64, 'Stage'));
		tab_group_assets.add(player1DropDown);
		tab_group_assets.add(player2DropDown);
		tab_group_assets.add(gfVersionDropDown);
		tab_group_assets.add(stageDropDown);

		UI_box.addGroup(tab_group_assets);
	}

	var stepperLength:FlxUINumericStepper;
	var check_mustHitSection:FlxUICheckBox;
	var check_changeBPM:FlxUICheckBox;
	var stepperSectionBPM:FlxUINumericStepper;
	var check_altAnim:FlxUICheckBox;

	function addSectionUI():Void
	{
		var tab_group_section = new FlxUI(null, UI_box);
		tab_group_section.name = 'Section';

		stepperLength = new FlxUINumericStepper(10, 10, 4, 0, 0, 999, 0);
		stepperLength.value = _song.notes[curSection].lengthInSteps;
		stepperLength.name = "section_length";

		stepperSectionBPM = new FlxUINumericStepper(10, 80, 1, Conductor.bpm, 0, 999, 0);
		stepperSectionBPM.value = Conductor.bpm;
		stepperSectionBPM.name = 'section_bpm';

		var stepperCopy:FlxUINumericStepper = new FlxUINumericStepper(120, 130, 1, 1, -999, 999, 0);

		var copyButton:FlxButton = new FlxButton(10, 130, "Copy last section", function()
		{
			copySection(Std.int(stepperCopy.value));
		});

		var clearSectionButton:FlxButton = new FlxButton(10, 155, "Clear", clearSection);

		var swapSection:FlxButton = new FlxButton(10, 180, "Swap section", function()
		{
			pushUndo();
			for (i in 0..._song.notes[curSection].sectionNotes.length)
			{
				var note = _song.notes[curSection].sectionNotes[i];
				note[1] = (note[1] + 4) % 8;
				_song.notes[curSection].sectionNotes[i] = note;
			}
			updateGrid();
		});

		check_mustHitSection = new FlxUICheckBox(10, 30, null, null, "Must hit section", 110);
		check_mustHitSection.name = 'check_mustHit';
		check_mustHitSection.checked = true;

		check_altAnim = new FlxUICheckBox(10, 210, null, null, "Alt Animation", 110);
		check_altAnim.name = 'check_altAnim';

		check_changeBPM = new FlxUICheckBox(10, 60, null, null, 'Change BPM', 110);
		check_changeBPM.name = 'check_changeBPM';

		tab_group_section.add(stepperLength);
		tab_group_section.add(stepperSectionBPM);
		tab_group_section.add(stepperCopy);
		tab_group_section.add(check_mustHitSection);
		tab_group_section.add(check_altAnim);
		tab_group_section.add(check_changeBPM);
		tab_group_section.add(copyButton);
		tab_group_section.add(clearSectionButton);
		tab_group_section.add(swapSection);

		UI_box.addGroup(tab_group_section);
	}

	var stepperSusLength:FlxUINumericStepper;

	function addNoteUI():Void
	{
		var tab_group_note = new FlxUI(null, UI_box);
		tab_group_note.name = 'Note';

		stepperSusLength = new FlxUINumericStepper(10, 10, Conductor.stepCrochet / 2, 0, 0, Conductor.stepCrochet * 16);
		stepperSusLength.value = 0;
		stepperSusLength.name = 'note_susLength';

		var applyLength:FlxButton = new FlxButton(100, 10, 'Apply');

		tab_group_note.add(stepperSusLength);
		tab_group_note.add(applyLength);

		UI_box.addGroup(tab_group_note);
	}

	function addEventsUI():Void
	{
		var tab_group_events = new FlxUI(null, UI_box);
		tab_group_events.name = 'Events';

		var presets:Array<String> = [
			"Change Character",
			"Camera Flash",
			"Screen Shake",
			"Add Camera Zoom",
			"Set Camera Zoom",
			"Play Animation",
			"Camera Focus",
			"Set Scroll Speed"
		];

		eventNameInput = new FlxUIInputText(10, 65, 180, "Change Character", 8);
		eventVal1Input = new FlxUIInputText(10, 115, 180, "dad", 8);
		eventVal2Input = new FlxUIInputText(10, 165, 180, "pico", 8);

		var presetDropDown = new FlxUIDropDownMenu(10, 20, FlxUIDropDownMenu.makeStrIdLabelArray(presets, true), function(idx:String)
		{
			var picked:String = presets[Std.parseInt(idx)];
			eventNameInput.text = picked;
			if (curSelectedEvent != null)
				curSelectedEvent[1] = picked;
		});

		var applyEventBtn:FlxButton = new FlxButton(10, 200, "Apply to Selected", function()
		{
			if (curSelectedEvent != null)
			{
				pushUndo();
				curSelectedEvent[1] = eventNameInput.text;
				curSelectedEvent[2] = eventVal1Input.text;
				curSelectedEvent[3] = eventVal2Input.text;
				updateGrid();
				autosaveSong();
			}
		});

		var addAtStrumBtn:FlxButton = new FlxButton(110, 200, "Add at Strumline", function()
		{
			addEventAtTime(Conductor.songPosition);
		});

		var eventHint:FlxText = new FlxText(10, 235, 380,
			"Change Character: V1 = bf/dad/gf, V2 = char name\n"
			+ "Camera Flash: V1 = #FFFFFF, V2 = duration (0.5)\n"
			+ "Screen Shake: V1 = intensity (0.015), V2 = time (0.25)\n"
			+ "Set Camera Zoom: V1 = zoom (1.2), V2 = speed (0.8)", 11);

		tab_group_events.add(new FlxText(10, 5, 120, 'Event Preset'));
		tab_group_events.add(new FlxText(10, 50, 120, 'Event Name'));
		tab_group_events.add(new FlxText(10, 100, 120, 'Value 1'));
		tab_group_events.add(new FlxText(10, 150, 120, 'Value 2'));
		tab_group_events.add(eventNameInput);
		tab_group_events.add(eventVal1Input);
		tab_group_events.add(eventVal2Input);
		tab_group_events.add(applyEventBtn);
		tab_group_events.add(addAtStrumBtn);
		tab_group_events.add(eventHint);
		tab_group_events.add(presetDropDown);

		UI_box.addGroup(tab_group_events);
	}

	function loadSong(daSong:String):Void
	{
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		FlxG.sound.playMusic(Paths.inst(daSong), 0.6);

		vocals = new FlxSound().loadEmbedded(Paths.voices(daSong));
		FlxG.sound.list.add(vocals);

		FlxG.sound.music.pause();
		vocals.pause();

		FlxG.sound.music.onComplete = function()
		{
			vocals.pause();
			vocals.time = 0;
			FlxG.sound.music.pause();
			FlxG.sound.music.time = 0;
			changeSection();
		};
	}

	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if (id == FlxUICheckBox.CLICK_EVENT)
		{
			var check:FlxUICheckBox = cast sender;
			var label = check.getLabel().text;
			switch (label)
			{
				case 'Must hit section':
					_song.notes[curSection].mustHitSection = check.checked;
					updateHeads();
				case 'Change BPM':
					_song.notes[curSection].changeBPM = check.checked;
					lastDrawnSection = -1;
					updateWaveform();
				case "Alt Animation":
					_song.notes[curSection].altAnim = check.checked;
			}
		}
		else if (id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
		{
			var nums:FlxUINumericStepper = cast sender;
			var wname = nums.name;
			if (wname == 'section_length')
			{
				_song.notes[curSection].lengthInSteps = Std.int(nums.value);
				updateGrid();
			}
			else if (wname == 'song_speed')
			{
				_song.speed = nums.value;
			}
			else if (wname == 'song_bpm')
			{
				tempBpm = Std.int(nums.value);
				Conductor.mapBPMChanges(_song);
				Conductor.changeBPM(Std.int(nums.value));
				lastDrawnSection = -1;
				updateWaveform();
			}
			else if (wname == 'note_susLength')
			{
				if (curSelectedNote != null)
				{
					pushUndo();
					curSelectedNote[2] = nums.value;
					updateGrid();
				}
			}
			else if (wname == 'section_bpm')
			{
				_song.notes[curSection].bpm = Std.int(nums.value);
				lastDrawnSection = -1;
				updateGrid();
			}
		}
	}

	function sectionStartTime(?sec:Int = -1):Float
	{
		if (sec < 0)
			sec = curSection;

		var daBPM:Int = _song.bpm;
		var daPos:Float = 0;
		for (i in 0...sec)
		{
			if (_song.notes[i] != null && _song.notes[i].changeBPM)
			{
				daBPM = _song.notes[i].bpm;
			}
			daPos += 4 * (1000 * 60 / daBPM);
		}
		return daPos;
	}

	function updateWaveform():Void
	{
		if (lastDrawnSection == curSection)
			return;
		lastDrawnSection = curSection;

		var bmp:BitmapData = waveformSprite.pixels;
		bmp.fillRect(new Rectangle(0, 0, bmp.width, bmp.height), 0x00000000);

		var startMs:Float = sectionStartTime(curSection);
		var endMs:Float = startMs + (Conductor.stepCrochet * _song.notes[curSection].lengthInSteps);

		if (showWaveformInst && FlxG.sound.music != null && @:privateAccess FlxG.sound.music._sound != null)
		{
			var instBuf:AudioBuffer = @:privateAccess FlxG.sound.music._sound.__buffer;
			drawBufferOnBitmap(bmp, instBuf, startMs, endMs, 0, GRID_SIZE * 4, 0x773498DB);
		}

		if (showWaveformVocals && vocals != null && @:privateAccess vocals._sound != null)
		{
			var vocBuf:AudioBuffer = @:privateAccess vocals._sound.__buffer;
			drawBufferOnBitmap(bmp, vocBuf, startMs, endMs, GRID_SIZE * 4, GRID_SIZE * 4, 0x77E91E63);
		}

		waveformSprite.dirty = true;
	}

	function drawBufferOnBitmap(bmp:BitmapData, buffer:AudioBuffer, startMs:Float, endMs:Float, offsetX:Int, widthPx:Int, color:Int):Void
	{
		if (buffer == null || buffer.data == null)
			return;

		var bytes:Bytes = buffer.data.toBytes();
		if (bytes == null || bytes.length == 0)
			return;

		var sampleRate:Int = buffer.sampleRate > 0 ? buffer.sampleRate : 44100;
		var channels:Int = buffer.channels > 0 ? buffer.channels : 2;
		var bytesPerSample:Int = Std.int(buffer.bitsPerSample / 8);
		if (bytesPerSample <= 0)
			bytesPerSample = 2;

		var frameSize:Int = channels * bytesPerSample;
		var totalFrames:Int = Std.int(bytes.length / frameSize);

		var startFrame:Int = Std.int((startMs / 1000.0) * sampleRate);
		var endFrame:Int = Std.int((endMs / 1000.0) * sampleRate);

		if (startFrame < 0) startFrame = 0;
		if (endFrame > totalFrames) endFrame = totalFrames;
		if (endFrame <= startFrame) return;

		var heightPx:Int = bmp.height;
		var framesPerPixel:Float = (endFrame - startFrame) / heightPx;
		var centerX:Float = offsetX + (widthPx * 0.5);

		for (y in 0...heightPx)
		{
			var fStart:Int = startFrame + Std.int(y * framesPerPixel);
			var fEnd:Int = startFrame + Std.int((y + 1) * framesPerPixel);
			if (fEnd <= fStart) fEnd = fStart + 1;
			if (fEnd > totalFrames) fEnd = totalFrames;

			var peak:Float = 0;
			var step:Int = Std.int(Math.max(1, (fEnd - fStart) / 16));
			var f:Int = fStart;
			while (f < fEnd)
			{
				var bytePos:Int = f * frameSize;
				if (bytePos + 1 < bytes.length)
				{
					var rawVal:Int = bytes.getUInt16(bytePos);
					if (rawVal > 32767) rawVal -= 65536;
					var amp:Float = Math.abs(rawVal / 32768.0);
					if (amp > peak) peak = amp;
				}
				f += step;
			}

			var halfBar:Int = Std.int(peak * (widthPx * 0.48));
			if (halfBar > 0)
			{
				bmp.fillRect(new Rectangle(centerX - halfBar, y, halfBar * 2, 1), color);
			}
		}
	}

	override function update(elapsed:Float)
	{
		updateHeads();
		var prevStep:Int = curStep;
		var prevBeat:Int = curBeat;
		curStep = recalculateSteps();

		Conductor.songPosition = FlxG.sound.music.time;
		_song.song = typingShit.text;

		var isTyping:Bool = typingShit.hasFocus || eventNameInput.hasFocus || eventVal1Input.hasFocus || eventVal2Input.hasFocus;

		if (FlxG.sound.music.playing)
		{
			if (playMetronome && curBeat != prevBeat && curBeat != lastMetroBeat)
			{
				lastMetroBeat = curBeat;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			}

			if (playHitsounds && curStep != prevStep && curStep != lastHitStep)
			{
				lastHitStep = curStep;
				for (n in _song.notes[curSection].sectionNotes)
				{
					var noteStep:Int = Math.floor(n[0] / Conductor.stepCrochet);
					if (noteStep == curStep)
					{
						FlxG.sound.play(Paths.sound('snap'), 0.45);
						break;
					}
				}
			}
		}

		strumLine.y = getYfromStrum((Conductor.songPosition - sectionStartTime()) % (Conductor.stepCrochet * _song.notes[curSection].lengthInSteps));

		if (curBeat % 4 == 0 && curStep >= 16 * (curSection + 1))
		{
			if (_song.notes[curSection + 1] == null)
				addSection();

			changeSection(curSection + 1, false);
		}
		else if (strumLine.y < -10)
		{
			if (_song.notes[curSection - 1] == null)
			{
				FlxG.sound.music.time = 0;
				vocals.time = FlxG.sound.music.time;
			}

			changeSection(curSection - 1, false);
		}

		if (FlxG.keys.pressed.CONTROL)
		{
			if (FlxG.keys.justPressed.Z)
				performUndo();
			else if (FlxG.keys.justPressed.Y)
				performRedo();
		}

		if (!isTyping && !FlxG.keys.pressed.CONTROL)
		{
			var laneKeys:Array<FlxKey> = [FlxKey.ONE, FlxKey.TWO, FlxKey.THREE, FlxKey.FOUR, FlxKey.FIVE, FlxKey.SIX, FlxKey.SEVEN, FlxKey.EIGHT];
			for (lane in 0...8)
			{
				if (FlxG.keys.anyJustPressed([laneKeys[lane]]))
					addNoteAtTime(Conductor.songPosition, lane);
			}
		}

		if (FlxG.mouse.justPressed)
		{
			if (FlxG.mouse.overlaps(curRenderedEvents))
			{
				curRenderedEvents.forEach(function(evSpr:FlxSprite)
				{
					if (FlxG.mouse.overlaps(evSpr))
					{
						var clickedEv:Array<Dynamic> = _song.events[evSpr.ID];
						if (FlxG.keys.pressed.CONTROL)
						{
							curSelectedEvent = clickedEv;
							eventNameInput.text = clickedEv[1];
							eventVal1Input.text = clickedEv[2];
							eventVal2Input.text = clickedEv[3];
						}
						else
						{
							pushUndo();
							_song.events.remove(clickedEv);
							updateGrid();
							autosaveSong();
						}
					}
				});
			}
			else if (FlxG.mouse.overlaps(curRenderedNotes))
			{
				curRenderedNotes.forEach(function(note:Note)
				{
					if (FlxG.mouse.overlaps(note))
					{
						if (FlxG.keys.pressed.CONTROL)
							selectNote(note);
						else
							deleteNote(note);
					}
				});
			}
			else if (FlxG.mouse.x >= eventGridBG.x
				&& FlxG.mouse.x < eventGridBG.x + eventGridBG.width
				&& FlxG.mouse.y >= eventGridBG.y
				&& FlxG.mouse.y < eventGridBG.y + (GRID_SIZE * _song.notes[curSection].lengthInSteps))
			{
				var evStrum:Float = getStrumTime(dummyArrow.y) + sectionStartTime();
				addEventAtTime(evStrum);
			}
			else if (FlxG.mouse.x >= gridBG.x
				&& FlxG.mouse.x < gridBG.x + gridBG.width
				&& FlxG.mouse.y >= gridBG.y
				&& FlxG.mouse.y < gridBG.y + (GRID_SIZE * _song.notes[curSection].lengthInSteps))
			{
				addNote();
			}
		}

		if (FlxG.mouse.x >= eventGridBG.x
			&& FlxG.mouse.x < gridBG.x + gridBG.width
			&& FlxG.mouse.y >= gridBG.y
			&& FlxG.mouse.y < gridBG.y + (GRID_SIZE * _song.notes[curSection].lengthInSteps))
		{
			dummyArrow.x = Math.floor((FlxG.mouse.x - eventGridBG.x) / GRID_SIZE) * GRID_SIZE + eventGridBG.x;
			if (FlxG.keys.pressed.SHIFT)
				dummyArrow.y = FlxG.mouse.y;
			else
				dummyArrow.y = Math.floor(FlxG.mouse.y / GRID_SIZE) * GRID_SIZE;
		}

		if (!isTyping)
		{
			if (FlxG.keys.justPressed.ENTER)
			{
				lastSection = curSection;
				PlayState.SONG = _song;
				FlxG.sound.music.stop();
				vocals.stop();
				FlxG.switchState(new PlayState());
			}

			if (FlxG.keys.justPressed.E)
				changeNoteSustain(Conductor.stepCrochet);
			if (FlxG.keys.justPressed.Q)
				changeNoteSustain(-Conductor.stepCrochet);

			if (FlxG.keys.justPressed.TAB)
			{
				if (FlxG.keys.pressed.SHIFT)
				{
					UI_box.selected_tab -= 1;
					if (UI_box.selected_tab < 0)
						UI_box.selected_tab = 4;
				}
				else
				{
					UI_box.selected_tab += 1;
					if (UI_box.selected_tab >= 5)
						UI_box.selected_tab = 0;
				}
			}

			if (FlxG.keys.justPressed.SPACE)
			{
				if (FlxG.sound.music.playing)
				{
					FlxG.sound.music.pause();
					vocals.pause();
				}
				else
				{
					vocals.play();
					FlxG.sound.music.play();
				}
			}

			if (FlxG.keys.justPressed.R)
			{
				if (FlxG.keys.pressed.SHIFT)
					resetSection(true);
				else
					resetSection();
			}

			if (FlxG.mouse.wheel != 0)
			{
				FlxG.sound.music.pause();
				vocals.pause();
				FlxG.sound.music.time -= (FlxG.mouse.wheel * Conductor.stepCrochet * 0.4);
				vocals.time = FlxG.sound.music.time;
			}

			if (!FlxG.keys.pressed.SHIFT)
			{
				if (FlxG.keys.pressed.W || FlxG.keys.pressed.S)
				{
					FlxG.sound.music.pause();
					vocals.pause();
					var daTime:Float = 700 * FlxG.elapsed;
					FlxG.sound.music.time += FlxG.keys.pressed.W ? -daTime : daTime;
					vocals.time = FlxG.sound.music.time;
				}
			}
			else
			{
				if (FlxG.keys.justPressed.W || FlxG.keys.justPressed.S)
				{
					FlxG.sound.music.pause();
					vocals.pause();
					var daTime:Float = Conductor.stepCrochet * 2;
					FlxG.sound.music.time += FlxG.keys.justPressed.W ? -daTime : daTime;
					vocals.time = FlxG.sound.music.time;
				}
			}

			var shiftThing:Int = FlxG.keys.pressed.SHIFT ? 4 : 1;
			if (FlxG.keys.justPressed.RIGHT || FlxG.keys.justPressed.D)
				changeSection(curSection + shiftThing);
			if (FlxG.keys.justPressed.LEFT || FlxG.keys.justPressed.A)
				changeSection(curSection - shiftThing);
		}

		_song.bpm = tempBpm;

		bpmTxt.text = "Time: " + Std.string(FlxMath.roundDecimal(Conductor.songPosition / 1000, 2))
			+ " / "
			+ Std.string(FlxMath.roundDecimal(FlxG.sound.music.length / 1000, 2))
			+ "\nSection: " + curSection
			+ "\nBPM: " + _song.bpm + " | Speed: " + _song.speed;
		super.update(elapsed);
	}

	function changeNoteSustain(value:Float):Void
	{
		if (curSelectedNote != null && curSelectedNote[2] != null)
		{
			pushUndo();
			curSelectedNote[2] += value;
			curSelectedNote[2] = Math.max(curSelectedNote[2], 0);
		}

		updateNoteUI();
		updateGrid();
	}

	function recalculateSteps():Int
	{
		var lastChange:BPMChangeEvent = {
			stepTime: 0,
			songTime: 0,
			bpm: 0
		}
		for (i in 0...Conductor.bpmChangeMap.length)
		{
			if (FlxG.sound.music.time > Conductor.bpmChangeMap[i].songTime)
				lastChange = Conductor.bpmChangeMap[i];
		}
		curStep = lastChange.stepTime + Math.floor((FlxG.sound.music.time - lastChange.songTime) / Conductor.stepCrochet);
		updateBeat();

		return curStep;
	}

	function resetSection(songBeginning:Bool = false):Void
	{
		FlxG.sound.music.pause();
		vocals.pause();

		FlxG.sound.music.time = sectionStartTime();

		if (songBeginning)
		{
			FlxG.sound.music.time = 0;
			curSection = 0;
		}

		vocals.time = FlxG.sound.music.time;
		updateCurStep();

		lastDrawnSection = -1;
		updateGrid();
		updateSectionUI();
	}

	function changeSection(sec:Int = 0, ?updateMusic:Bool = true):Void
	{
		if (_song.notes[sec] != null)
		{
			curSection = sec;

			if (updateMusic)
			{
				FlxG.sound.music.pause();
				vocals.pause();
				FlxG.sound.music.time = sectionStartTime();
				vocals.time = FlxG.sound.music.time;
				updateCurStep();
			}

			lastDrawnSection = -1;
			updateGrid();
			updateSectionUI();
		}
	}

	function hasNoteAt(secIdx:Int, strumTime:Float, lane:Int):Bool
	{
		for (existing in _song.notes[secIdx].sectionNotes)
		{
			if (Math.abs(existing[0] - strumTime) < 5 && existing[1] == lane)
				return true;
		}
		return false;
	}

	function copySection(?sectionNum:Int = 1)
	{
		var daSec = FlxMath.maxInt(curSection, sectionNum);
		if (_song.notes[daSec - sectionNum] == null)
			return;

		pushUndo();
		for (note in _song.notes[daSec - sectionNum].sectionNotes)
		{
			var strum = note[0] + Conductor.stepCrochet * (_song.notes[daSec].lengthInSteps * sectionNum);
			if (!hasNoteAt(daSec, strum, note[1]))
			{
				_song.notes[daSec].sectionNotes.push([strum, note[1], note[2]]);
			}
		}

		updateGrid();
	}

	function updateSectionUI():Void
	{
		var sec = _song.notes[curSection];

		stepperLength.value = sec.lengthInSteps;
		check_mustHitSection.checked = sec.mustHitSection;
		check_altAnim.checked = sec.altAnim;
		check_changeBPM.checked = sec.changeBPM;
		stepperSectionBPM.value = sec.bpm;

		updateHeads();
	}

	function updateHeads():Void
	{
		if (check_mustHitSection.checked)
		{
			leftIcon.changeIcon(_song.player1);
			rightIcon.changeIcon(_song.player2);
		}
		else
		{
			leftIcon.changeIcon(_song.player2);
			rightIcon.changeIcon(_song.player1);
		}
	}

	function updateNoteUI():Void
	{
		if (curSelectedNote != null)
			stepperSusLength.value = curSelectedNote[2];
	}

	function updateGrid():Void
	{
		while (curRenderedNotes.members.length > 0)
			curRenderedNotes.remove(curRenderedNotes.members[0], true);

		while (curRenderedSustains.members.length > 0)
			curRenderedSustains.remove(curRenderedSustains.members[0], true);

		while (curRenderedEvents.members.length > 0)
			curRenderedEvents.remove(curRenderedEvents.members[0], true);

		while (ghostNotes.members.length > 0)
			ghostNotes.remove(ghostNotes.members[0], true);

		while (ghostSustains.members.length > 0)
			ghostSustains.remove(ghostSustains.members[0], true);

		if (_song.notes[curSection].changeBPM && _song.notes[curSection].bpm > 0)
		{
			Conductor.changeBPM(_song.notes[curSection].bpm);
		}
		else
		{
			var daBPM:Int = _song.bpm;
			for (i in 0...curSection)
				if (_song.notes[i].changeBPM)
					daBPM = _song.notes[i].bpm;
			Conductor.changeBPM(daBPM);
		}

		updateWaveform();

		renderSectionNotes(curSection, curRenderedNotes, curRenderedSustains, 1.0, 0);

		var secStart:Float = sectionStartTime(curSection);
		var secEnd:Float = secStart + (Conductor.stepCrochet * _song.notes[curSection].lengthInSteps);

		for (idx in 0..._song.events.length)
		{
			var ev:Array<Dynamic> = _song.events[idx];
			var evTime:Float = ev[0];
			if (evTime >= secStart && evTime < secEnd)
			{
				var evSpr:FlxSprite = new FlxSprite(eventGridBG.x + 4, Math.floor(getYfromStrum(evTime - secStart)) + 4).makeGraphic(GRID_SIZE - 8, GRID_SIZE - 8, 0xFFBB6BD9);
				evSpr.ID = idx;
				curRenderedEvents.add(evSpr);
			}
		}

		if (curSection - 1 >= 0 && _song.notes[curSection - 1] != null)
		{
			prevGridBG.visible = true;
			renderSectionNotes(curSection - 1, ghostNotes, ghostSustains, 0.35, -GRID_SIZE * 16);
		}
		else
		{
			prevGridBG.visible = false;
		}

		if (_song.notes[curSection + 1] != null)
		{
			nextGridBG.visible = true;
			renderSectionNotes(curSection + 1, ghostNotes, ghostSustains, 0.35, GRID_SIZE * 16);
		}
		else
		{
			nextGridBG.visible = false;
		}
	}

	function renderSectionNotes(secIdx:Int, noteGrp:FlxTypedGroup<Note>, susGrp:FlxTypedGroup<FlxSprite>, alphaVal:Float, offsetY:Float):Void
	{
		var sectionInfo:Array<Dynamic> = _song.notes[secIdx].sectionNotes;
		var secStart:Float = sectionStartTime(secIdx);

		for (i in sectionInfo)
		{
			var daNoteInfo = i[1];
			var daStrumTime = i[0];
			var daSus = i[2];

			var note:Note = new Note(daStrumTime, daNoteInfo % 4);
			note.sustainLength = daSus;
			note.setGraphicSize(GRID_SIZE, GRID_SIZE);
			note.updateHitbox();
			note.x = Math.floor(GRID_X + (daNoteInfo * GRID_SIZE));
			note.y = Math.floor(getYfromStrum((daStrumTime - secStart) % (Conductor.stepCrochet * _song.notes[secIdx].lengthInSteps)) + offsetY);
			note.alpha = alphaVal;

			noteGrp.add(note);

			if (daSus > 0)
			{
				var sustainVis:FlxSprite = new FlxSprite(note.x + (GRID_SIZE / 2) - 4,
					note.y + GRID_SIZE).makeGraphic(8, Math.floor(FlxMath.remapToRange(daSus, 0, Conductor.stepCrochet * 16, 0, gridBG.height)));
				sustainVis.alpha = alphaVal;
				susGrp.add(sustainVis);
			}
		}
	}

	private function addSection(lengthInSteps:Int = 16):Void
	{
		var sec:SwagSection = {
			lengthInSteps: lengthInSteps,
			bpm: _song.bpm,
			changeBPM: false,
			mustHitSection: true,
			sectionNotes: new Array<Dynamic>(),
			typeOfSection: 0,
			altAnim: false
		};

		_song.notes.push(sec);
	}

	function selectNote(note:Note):Void
	{
		var swagNum:Int = 0;

		for (i in _song.notes[curSection].sectionNotes)
		{
			if (Math.abs(i[0] - note.strumTime) < 2 && i[1] % 4 == note.noteData)
			{
				curSelectedNote = _song.notes[curSection].sectionNotes[swagNum];
			}

			swagNum += 1;
		}

		updateGrid();
		updateNoteUI();
	}

	function deleteNote(note:Note):Void
	{
		pushUndo();
		for (i in _song.notes[curSection].sectionNotes)
		{
			if (Math.abs(i[0] - note.strumTime) < 2 && i[1] % 4 == note.noteData)
			{
				_song.notes[curSection].sectionNotes.remove(i);
				break;
			}
		}

		updateGrid();
		autosaveSong();
	}

	function clearSection():Void
	{
		pushUndo();
		_song.notes[curSection].sectionNotes = new Array<Dynamic>();
		updateGrid();
		autosaveSong();
	}

	private function addEventAtTime(rawStrum:Float):Void
	{
		var evStrum:Float = rawStrum;
		if (!FlxG.keys.pressed.SHIFT)
		{
			var stepMs:Float = Conductor.stepCrochet;
			evStrum = Math.round(rawStrum / stepMs) * stepMs;
		}

		pushUndo();

		for (ev in _song.events)
		{
			if (Math.abs(ev[0] - evStrum) < 5)
			{
				ev[1] = eventNameInput.text;
				ev[2] = eventVal1Input.text;
				ev[3] = eventVal2Input.text;
				curSelectedEvent = ev;
				updateGrid();
				autosaveSong();
				return;
			}
		}

		var newEv:Array<Dynamic> = [evStrum, eventNameInput.text, eventVal1Input.text, eventVal2Input.text];
		_song.events.push(newEv);
		curSelectedEvent = newEv;

		updateGrid();
		autosaveSong();
	}

	private function addNote():Void
	{
		var noteStrum = getStrumTime(dummyArrow.y) + sectionStartTime();
		var noteData = Math.floor((FlxG.mouse.x - GRID_X) / GRID_SIZE);
		if (noteData < 0 || noteData > 7)
			return;
		addNoteAtTime(noteStrum, noteData);
	}

	private function addNoteAtTime(rawStrum:Float, noteData:Int):Void
	{
		var noteStrum:Float = rawStrum;
		if (!FlxG.keys.pressed.SHIFT)
		{
			var stepMs:Float = Conductor.stepCrochet;
			noteStrum = Math.round(rawStrum / stepMs) * stepMs;
		}

		pushUndo();

		for (existing in _song.notes[curSection].sectionNotes)
		{
			if (Math.abs(existing[0] - noteStrum) < 5 && existing[1] == noteData)
			{
				_song.notes[curSection].sectionNotes.remove(existing);
				updateGrid();
				autosaveSong();
				return;
			}
		}

		var noteSus = 0;
		_song.notes[curSection].sectionNotes.push([noteStrum, noteData, noteSus]);
		curSelectedNote = _song.notes[curSection].sectionNotes[_song.notes[curSection].sectionNotes.length - 1];

		if (FlxG.keys.pressed.CONTROL)
		{
			var mirrorLane:Int = (noteData + 4) % 8;
			if (!hasNoteAt(curSection, noteStrum, mirrorLane))
				_song.notes[curSection].sectionNotes.push([noteStrum, mirrorLane, noteSus]);
		}

		updateGrid();
		updateNoteUI();
		autosaveSong();
	}

	function getStrumTime(yPos:Float):Float
	{
		return FlxMath.remapToRange(yPos, gridBG.y, gridBG.y + gridBG.height, 0, 16 * Conductor.stepCrochet);
	}

	function getYfromStrum(strumTime:Float):Float
	{
		return FlxMath.remapToRange(strumTime, 0, 16 * Conductor.stepCrochet, gridBG.y, gridBG.y + gridBG.height);
	}

	function loadJson(song:String):Void
	{
		PlayState.SONG = Song.loadFromJson(song.toLowerCase(), song.toLowerCase());
		FlxG.resetState();
	}

	function loadAutosave():Void
	{
		PlayState.SONG = Song.parseJSONshit(FlxG.save.data.autosave);
		FlxG.resetState();
	}

	function autosaveSong():Void
	{
		FlxG.save.data.autosave = Json.stringify({
			"song": _song
		});
		FlxG.save.flush();
	}

	private function saveLevel()
	{
		var data:String = Song.convertToAJFormat(_song);

		if ((data != null) && (data.length > 0))
		{
			_file = new FileReference();
			_file.addEventListener(Event.COMPLETE, onSaveComplete);
			_file.addEventListener(Event.CANCEL, onSaveCancel);
			_file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_file.save(data.trim(), _song.song.toLowerCase() + ".json");
		}
	}

	function onSaveComplete(_):Void
	{
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	function onSaveCancel(_):Void
	{
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	function onSaveError(_):Void
	{
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}
}


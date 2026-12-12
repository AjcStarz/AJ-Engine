package;

import Section.SwagSection;
import haxe.Json;
import lime.utils.Assets;

using StringTools;

typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var events:Array<Dynamic>;
	var bpm:Int;
	var needsVoices:Bool;
	var speed:Float;

	var player1:String;
	var player2:String;
	var stage:String;
	var gfVersion:String;
	var validScore:Bool;
}

class Song
{
	public var song:String;
	public var notes:Array<SwagSection>;
	public var events:Array<Dynamic>;
	public var bpm:Int;
	public var needsVoices:Bool = true;
	public var speed:Float = 1;

	public var player1:String = 'bf';
	public var player2:String = 'dad';
	public var stage:String = '';
	public var gfVersion:String = '';

	public function new(song, notes, bpm)
	{
		this.song = song;
		this.notes = notes;
		this.bpm = bpm;
		this.events = new Array<Dynamic>();
	}

	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		var rawJson = Assets.getText(Paths.json(folder.toLowerCase() + '/' + jsonInput.toLowerCase())).trim();

		while (!rawJson.endsWith("}"))
		{
			rawJson = rawJson.substr(0, rawJson.length - 1);
		}

		return parseJSONshit(rawJson);
	}

	public static function parseJSONshit(rawJson:String):SwagSong
	{
		var parsed:Dynamic = Json.parse(rawJson);

		if (parsed.ajFormat != null && parsed.ajFormat == 1)
		{
			return parseAJFormat(parsed);
		}

		var swagShit:SwagSong = cast parsed.song;
		if (swagShit.events == null)
			swagShit.events = new Array<Dynamic>();
		swagShit.validScore = true;
		return swagShit;
	}

	public static function parseAJFormat(data:Dynamic):SwagSong
	{
		var bpm:Int = data.bpm != null ? data.bpm : 100;
		var stepCrochet:Float = (60.0 / bpm) * 1000.0 / 4.0;
		var sectionCrochet:Float = stepCrochet * 16.0;

		var rawNotes:Array<Dynamic> = data.notes != null ? data.notes : new Array<Dynamic>();
		rawNotes.sort(function(a:Dynamic, b:Dynamic):Int
		{
			return a.t < b.t ? -1 : (a.t > b.t ? 1 : 0);
		});

		var maxTime:Float = 0;
		for (n in rawNotes)
		{
			if (n.t > maxTime)
				maxTime = n.t;
		}

		var totalSections:Int = Math.floor(maxTime / sectionCrochet) + 1;
		if (totalSections < 1)
			totalSections = 1;

		var sections:Array<SwagSection> = new Array<SwagSection>();
		for (i in 0...totalSections)
		{
			sections.push({
				lengthInSteps: 16,
				bpm: bpm,
				changeBPM: false,
				mustHitSection: true,
				sectionNotes: new Array<Dynamic>(),
				typeOfSection: 0,
				altAnim: false
			});
		}

		for (n in rawNotes)
		{
			var strumTime:Float = n.t;
			var lane:Int = n.d;
			var susLen:Float = n.l != null ? n.l : 0;
			var noteType:Dynamic = n.type != null ? n.type : "";

			var secIndex:Int = Math.floor(strumTime / sectionCrochet);
			if (secIndex < 0)
				secIndex = 0;
			while (sections.length <= secIndex)
			{
				sections.push({
					lengthInSteps: 16,
					bpm: bpm,
					changeBPM: false,
					mustHitSection: true,
					sectionNotes: new Array<Dynamic>(),
					typeOfSection: 0,
					altAnim: false
				});
			}

			sections[secIndex].sectionNotes.push([strumTime, lane, susLen, noteType]);
		}

		if (data.sections != null)
		{
			var secMeta:Array<Dynamic> = data.sections;
			for (i in 0...secMeta.length)
			{
				if (i < sections.length && secMeta[i] != null)
				{
					if (secMeta[i].mustHitSection != null)
					{
						var mustHit:Bool = secMeta[i].mustHitSection;
						sections[i].mustHitSection = mustHit;
						if (!mustHit)
						{
							for (note in sections[i].sectionNotes)
							{
								note[1] = (note[1] + 4) % 8;
							}
						}
					}
					if (secMeta[i].changeBPM != null)
						sections[i].changeBPM = secMeta[i].changeBPM;
					if (secMeta[i].bpm != null)
						sections[i].bpm = secMeta[i].bpm;
					if (secMeta[i].altAnim != null)
						sections[i].altAnim = secMeta[i].altAnim;
				}
			}
		}

		var rawEvents:Array<Dynamic> = data.events != null ? data.events : new Array<Dynamic>();
		var parsedEvents:Array<Dynamic> = new Array<Dynamic>();
		for (ev in rawEvents)
		{
			parsedEvents.push([
				ev.t != null ? ev.t : 0,
				ev.name != null ? ev.name : "",
				ev.v1 != null ? ev.v1 : "",
				ev.v2 != null ? ev.v2 : ""
			]);
		}

		return {
			song: data.song != null ? data.song : "Unknown",
			notes: sections,
			events: parsedEvents,
			bpm: bpm,
			needsVoices: data.needsVoices != null ? data.needsVoices : true,
			speed: data.speed != null ? data.speed : 1.0,
			player1: data.player1 != null ? data.player1 : "bf",
			player2: data.player2 != null ? data.player2 : "dad",
			stage: data.stage != null ? data.stage : "stage",
			gfVersion: data.gfVersion != null ? data.gfVersion : "gf",
			validScore: true
		};
	}

	public static function convertToAJFormat(swagSong:SwagSong):String
	{
		var flatNotes:Array<Dynamic> = new Array<Dynamic>();
		var secMeta:Array<Dynamic> = new Array<Dynamic>();

		for (sec in swagSong.notes)
		{
			secMeta.push({
				mustHitSection: sec.mustHitSection,
				changeBPM: sec.changeBPM,
				bpm: sec.bpm,
				altAnim: sec.altAnim
			});

			for (n in sec.sectionNotes)
			{
				var rawLane:Int = Std.int(n[1]);
				var trueLane:Int = sec.mustHitSection ? rawLane : (rawLane + 4) % 8;

				flatNotes.push({
					t: n[0],
					d: trueLane,
					l: n[2] != null ? n[2] : 0,
					type: n.length > 3 && n[3] != null ? n[3] : ""
				});
			}
		}

		flatNotes.sort(function(a:Dynamic, b:Dynamic):Int
		{
			return a.t < b.t ? -1 : (a.t > b.t ? 1 : 0);
		});

		var flatEvents:Array<Dynamic> = new Array<Dynamic>();
		if (swagSong.events != null)
		{
			for (ev in swagSong.events)
			{
				flatEvents.push({
					t: ev[0],
					name: ev[1],
					v1: ev[2],
					v2: ev[3]
				});
			}
		}

		flatEvents.sort(function(a:Dynamic, b:Dynamic):Int
		{
			return a.t < b.t ? -1 : (a.t > b.t ? 1 : 0);
		});

		var outObj:Dynamic = {
			ajFormat: 1,
			song: swagSong.song,
			bpm: swagSong.bpm,
			speed: swagSong.speed,
			needsVoices: swagSong.needsVoices,
			player1: swagSong.player1,
			player2: swagSong.player2,
			stage: swagSong.stage,
			gfVersion: swagSong.gfVersion,
			sections: secMeta,
			notes: flatNotes,
			events: flatEvents
		};

		return Json.stringify(outObj, null, "\t");
	}
}

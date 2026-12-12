package;

import flixel.FlxG;

class Highscore
{
	#if (haxe >= "4.0.0")
	public static var songScores:Map<String, Int> = new Map();
	public static var songRating:Map<String, String> = new Map();
	public static var songAccuracy:Map<String, Float> = new Map();
	#else
	public static var songScores:Map<String, Int> = new Map<String, Int>();
	public static var songRating:Map<String, String> = new Map<String, String>();
	public static var songAccuracy:Map<String, Float> = new Map<String, Float>();
	#end

	public static function saveScore(song:String, score:Int = 0, ?diff:Int = 0):Void
	{
		var daSong:String = formatSong(song, diff);

		#if !switch
		NGio.postScore(score, song);
		#end

		if (songScores.exists(daSong))
		{
			if (songScores.get(daSong) < score)
				setScore(daSong, score);
		}
		else
			setScore(daSong, score);
	}

	public static function saveRating(song:String, rating:String, ?diff:Int = 0, ?accuracy:Float = 0):Void
	{
		var daSong:String = formatSong(song, diff);

		if (songRating.exists(daSong))
		{
			var oldAcc:Float = songAccuracy.exists(daSong) ? songAccuracy.get(daSong) : 0;
			if (accuracy >= oldAcc)
				setRating(daSong, rating, accuracy);
		}
		else
			setRating(daSong, rating, accuracy);
	}

	public static function saveWeekScore(week:Int = 1, score:Int = 0, ?diff:Int = 0):Void
	{
		#if !switch
		NGio.postScore(score, "Week " + week);
		#end

		var daWeek:String = formatSong('week' + week, diff);

		if (songScores.exists(daWeek))
		{
			if (songScores.get(daWeek) < score)
				setScore(daWeek, score);
		}
		else
			setScore(daWeek, score);
	}

	static function setScore(song:String, score:Int):Void
	{
		songScores.set(song, score);
		FlxG.save.data.songScores = songScores;
		FlxG.save.flush();
	}

	static function setRating(song:String, rating:String, accuracy:Float):Void
	{
		songRating.set(song, rating);
		songAccuracy.set(song, accuracy);
		FlxG.save.data.songRating = songRating;
		FlxG.save.data.songAccuracy = songAccuracy;
		FlxG.save.flush();
	}

	public static function formatSong(song:String, diff:Int):String
	{
		var daSong:String = song;

		if (diff == 0)
			daSong += '-easy';
		else if (diff == 2)
			daSong += '-hard';

		return daSong;
	}

	public static function getScore(song:String, diff:Int):Int
	{
		if (!songScores.exists(formatSong(song, diff)))
			setScore(formatSong(song, diff), 0);

		return songScores.get(formatSong(song, diff));
	}

	public static function getRating(song:String, diff:Int):String
	{
		var daSong:String = formatSong(song, diff);
		if (!songRating.exists(daSong))
			return "UNRATED";

		return songRating.get(daSong);
	}

	public static function getWeekScore(week:Int, diff:Int):Int
	{
		if (!songScores.exists(formatSong('week' + week, diff)))
			setScore(formatSong('week' + week, diff), 0);

		return songScores.get(formatSong('week' + week, diff));
	}

	public static function load():Void
	{
		if (FlxG.save.data.songScores != null)
		{
			songScores = FlxG.save.data.songScores;
		}
		if (FlxG.save.data.songRating != null)
		{
			songRating = FlxG.save.data.songRating;
		}
		if (FlxG.save.data.songAccuracy != null)
		{
			songAccuracy = FlxG.save.data.songAccuracy;
		}
	}
}

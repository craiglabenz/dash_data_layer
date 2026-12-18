import 'dart:convert';

import 'package:data_layer/data_layer.dart';
import 'package:hive_ce/hive.dart';

enum GameGenre {
  rpg('RPG', '⚔️'),
  action('Action', '🔥'),
  indie('Indie', '✨'),
  platformer('Platformer', '🍄'),
  strategy('Strategy', '♟️'),
  puzzle('Puzzle', '🧩');

  const GameGenre(this.label, this.emoji);
  final String label;
  final String emoji;
}

enum GamePlatform {
  switchConsole('Switch'),
  pc('PC'),
  playstation('PlayStation'),
  retro('Retro');

  const GamePlatform(this.label);
  final String label;
}

class VideoGame {
  const VideoGame({
    this.id,
    required this.title,
    required this.genre,
    required this.platform,
    required this.releaseYear,
    required this.rating,
    required this.studio,
    this.emoji = '🎮',
  });

  final String? id;
  final String title;
  final GameGenre genre;
  final GamePlatform platform;
  final int releaseYear;
  final int rating;
  final String studio;
  final String emoji;

  VideoGame copyWith({
    String? id,
    String? title,
    GameGenre? genre,
    GamePlatform? platform,
    int? releaseYear,
    int? rating,
    String? studio,
    String? emoji,
  }) {
    return VideoGame(
      id: id ?? this.id,
      title: title ?? this.title,
      genre: genre ?? this.genre,
      platform: platform ?? this.platform,
      releaseYear: releaseYear ?? this.releaseYear,
      rating: rating ?? this.rating,
      studio: studio ?? this.studio,
      emoji: emoji ?? this.emoji,
    );
  }

  Json toJson() => {
    'id': id,
    'title': title,
    'genre': genre.name,
    'platform': platform.name,
    'releaseYear': releaseYear,
    'rating': rating,
    'studio': studio,
    'emoji': emoji,
  };

  factory VideoGame.fromJson(Json map) => VideoGame(
    id: map['id'] as String?,
    title: map['title'] as String,
    genre: GameGenre.values.byName(map['genre'] as String),
    platform: GamePlatform.values.byName(map['platform'] as String),
    releaseYear: map['releaseYear'] as int,
    rating: map['rating'] as int,
    studio: map['studio'] as String,
    emoji: map['emoji'] as String? ?? '🎮',
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoGame &&
          id == other.id &&
          title == other.title &&
          genre == other.genre &&
          platform == other.platform &&
          releaseYear == other.releaseYear &&
          rating == other.rating &&
          studio == other.studio &&
          emoji == other.emoji;

  @override
  int get hashCode =>
      Object.hash(id, title, genre, platform, releaseYear, rating, studio, emoji);

  @override
  String toString() => 'VideoGame(id: $id, title: $title, rating: $rating)';

  static int _idCounter = 0;

  static CreationBindings<VideoGame> get bindings =>
      CreationBindings<VideoGame>(
        fromJson: VideoGame.fromJson,
        toJson: (game) => game.toJson(),
        getId: (game) => game.id,
        save: (game) => game.id != null
            ? game
            : game.copyWith(
                id: 'game-${DateTime.now().millisecondsSinceEpoch}-${_idCounter++}',
              ),
      );
}

class VideoGameAdapter extends TypeAdapter<VideoGame> {
  @override
  final int typeId = 10;

  @override
  VideoGame read(BinaryReader reader) {
    final jsonStr = reader.readString();
    return VideoGame.fromJson(jsonDecode(jsonStr) as Json);
  }

  @override
  void write(BinaryWriter writer, VideoGame obj) {
    writer.writeString(jsonEncode(obj.toJson()));
  }
}

class GameFilter extends Filter implements LocalFilter<VideoGame> {
  const GameFilter({
    this.titleQuery,
    this.genre,
    this.platform,
    this.minRating,
  });

  final String? titleQuery;
  final GameGenre? genre;
  final GamePlatform? platform;
  final int? minRating;

  String? get normalizedTitleQuery {
    final q = titleQuery?.trim().toLowerCase();
    return (q == null || q.isEmpty) ? null : q;
  }

  bool get isEmpty =>
      normalizedTitleQuery == null &&
      genre == null &&
      platform == null &&
      minRating == null;

  @override
  bool matches(VideoGame game) {
    final q = normalizedTitleQuery;
    if (q != null && !game.title.toLowerCase().contains(q)) return false;
    if (genre != null && game.genre != genre) return false;
    if (platform != null && game.platform != platform) return false;
    if (minRating != null && game.rating < minRating!) return false;
    return true;
  }

  @override
  CacheKey get cacheKey =>
      'game_filter:${normalizedTitleQuery ?? '*'}:'
      '${genre?.name ?? '*'}:${platform?.name ?? '*'}:${minRating ?? '*'}';

  @override
  Json toJson() => {
    if (normalizedTitleQuery != null) 'titleQuery': normalizedTitleQuery,
    if (genre != null) 'genre': genre!.name,
    if (platform != null) 'platform': platform!.name,
    if (minRating != null) 'minRating': minRating,
  };

  @override
  Params toParams() => {
    if (normalizedTitleQuery != null) 'titleQuery': normalizedTitleQuery!,
    if (genre != null) 'genre': genre!.name,
    if (platform != null) 'platform': platform!.name,
    if (minRating != null) 'minRating': minRating.toString(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameFilter &&
          normalizedTitleQuery == other.normalizedTitleQuery &&
          genre == other.genre &&
          platform == other.platform &&
          minRating == other.minRating;

  @override
  int get hashCode =>
      Object.hash(normalizedTitleQuery, genre, platform, minRating);

  @override
  String toString() =>
      'GameFilter(title: ${normalizedTitleQuery ?? 'Any'}, '
      'genre: ${genre?.label ?? 'Any'}, '
      'platform: ${platform?.label ?? 'Any'}, '
      'minRating: ${minRating ?? 'Any'})';
}

/// Curated catalog of 24 video games seeded into the simulated remote database.
final List<VideoGame> seedVideoGames = [
  const VideoGame(
    id: 'game-01',
    title: 'The Legend of Zelda: Breath of the Wild',
    genre: GameGenre.action,
    platform: GamePlatform.switchConsole,
    releaseYear: 2017,
    rating: 97,
    studio: 'Nintendo EPD',
    emoji: '🗡️',
  ),
  const VideoGame(
    id: 'game-02',
    title: 'Elden Ring',
    genre: GameGenre.rpg,
    platform: GamePlatform.pc,
    releaseYear: 2022,
    rating: 96,
    studio: 'FromSoftware',
    emoji: '💍',
  ),
  const VideoGame(
    id: 'game-03',
    title: 'Baldur\'s Gate 3',
    genre: GameGenre.rpg,
    platform: GamePlatform.pc,
    releaseYear: 2023,
    rating: 96,
    studio: 'Larian Studios',
    emoji: '🐉',
  ),
  const VideoGame(
    id: 'game-04',
    title: 'Hades',
    genre: GameGenre.indie,
    platform: GamePlatform.switchConsole,
    releaseYear: 2020,
    rating: 93,
    studio: 'Supergiant Games',
    emoji: '🔥',
  ),
  const VideoGame(
    id: 'game-05',
    title: 'Celeste',
    genre: GameGenre.platformer,
    platform: GamePlatform.pc,
    releaseYear: 2018,
    rating: 94,
    studio: 'Maddy Makes Games',
    emoji: '🍓',
  ),
  const VideoGame(
    id: 'game-06',
    title: 'Hollow Knight',
    genre: GameGenre.indie,
    platform: GamePlatform.switchConsole,
    releaseYear: 2017,
    rating: 90,
    studio: 'Team Cherry',
    emoji: '🪲',
  ),
  const VideoGame(
    id: 'game-07',
    title: 'Portal 2',
    genre: GameGenre.puzzle,
    platform: GamePlatform.pc,
    releaseYear: 2011,
    rating: 95,
    studio: 'Valve',
    emoji: '🌀',
  ),
  const VideoGame(
    id: 'game-08',
    title: 'Chrono Trigger',
    genre: GameGenre.rpg,
    platform: GamePlatform.retro,
    releaseYear: 1995,
    rating: 96,
    studio: 'Square',
    emoji: '⏳',
  ),
  const VideoGame(
    id: 'game-09',
    title: 'Super Mario Odyssey',
    genre: GameGenre.platformer,
    platform: GamePlatform.switchConsole,
    releaseYear: 2017,
    rating: 97,
    studio: 'Nintendo EPD',
    emoji: '🧢',
  ),
  const VideoGame(
    id: 'game-10',
    title: 'God of War Ragnarök',
    genre: GameGenre.action,
    platform: GamePlatform.playstation,
    releaseYear: 2022,
    rating: 94,
    studio: 'Santa Monica Studio',
    emoji: '🪓',
  ),
  const VideoGame(
    id: 'game-11',
    title: 'Stardew Valley',
    genre: GameGenre.indie,
    platform: GamePlatform.pc,
    releaseYear: 2016,
    rating: 89,
    studio: 'ConcernedApe',
    emoji: '🌾',
  ),
  const VideoGame(
    id: 'game-12',
    title: 'Civilization VI',
    genre: GameGenre.strategy,
    platform: GamePlatform.pc,
    releaseYear: 2016,
    rating: 88,
    studio: 'Firaxis Games',
    emoji: '🏛️',
  ),
  const VideoGame(
    id: 'game-13',
    title: 'Super Metroid',
    genre: GameGenre.action,
    platform: GamePlatform.retro,
    releaseYear: 1994,
    rating: 96,
    studio: 'Nintendo R&D1',
    emoji: '👾',
  ),
  const VideoGame(
    id: 'game-14',
    title: 'Bloodborne',
    genre: GameGenre.action,
    platform: GamePlatform.playstation,
    releaseYear: 2015,
    rating: 92,
    studio: 'FromSoftware',
    emoji: '🌙',
  ),
  const VideoGame(
    id: 'game-15',
    title: 'Into the Breach',
    genre: GameGenre.strategy,
    platform: GamePlatform.switchConsole,
    releaseYear: 2018,
    rating: 90,
    studio: 'Subset Games',
    emoji: '🤖',
  ),
  const VideoGame(
    id: 'game-16',
    title: 'Tetris Effect: Connected',
    genre: GameGenre.puzzle,
    platform: GamePlatform.playstation,
    releaseYear: 2018,
    rating: 89,
    studio: 'Enhance',
    emoji: '🧱',
  ),
  const VideoGame(
    id: 'game-17',
    title: 'Outer Wilds',
    genre: GameGenre.indie,
    platform: GamePlatform.pc,
    releaseYear: 2019,
    rating: 85,
    studio: 'Mobius Digital',
    emoji: '🪐',
  ),
  const VideoGame(
    id: 'game-18',
    title: 'Astro Bot',
    genre: GameGenre.platformer,
    platform: GamePlatform.playstation,
    releaseYear: 2024,
    rating: 94,
    studio: 'Team Asobi',
    emoji: '🚀',
  ),
  const VideoGame(
    id: 'game-19',
    title: 'Fire Emblem: Three Houses',
    genre: GameGenre.strategy,
    platform: GamePlatform.switchConsole,
    releaseYear: 2019,
    rating: 89,
    studio: 'Intelligent Systems',
    emoji: '🛡️',
  ),
  const VideoGame(
    id: 'game-20',
    title: 'Baba Is You',
    genre: GameGenre.puzzle,
    platform: GamePlatform.pc,
    releaseYear: 2019,
    rating: 87,
    studio: 'Hempuli',
    emoji: '🐑',
  ),
  const VideoGame(
    id: 'game-21',
    title: 'Persona 5 Royal',
    genre: GameGenre.rpg,
    platform: GamePlatform.playstation,
    releaseYear: 2020,
    rating: 95,
    studio: 'Atlus',
    emoji: '🎭',
  ),
  const VideoGame(
    id: 'game-22',
    title: 'Super Mario World',
    genre: GameGenre.platformer,
    platform: GamePlatform.retro,
    releaseYear: 1990,
    rating: 94,
    studio: 'Nintendo EAD',
    emoji: '🦖',
  ),
  const VideoGame(
    id: 'game-23',
    title: 'Balatro',
    genre: GameGenre.indie,
    platform: GamePlatform.pc,
    releaseYear: 2024,
    rating: 90,
    studio: 'LocalThunk',
    emoji: '🃏',
  ),
  const VideoGame(
    id: 'game-24',
    title: 'XCOM 2',
    genre: GameGenre.strategy,
    platform: GamePlatform.pc,
    releaseYear: 2016,
    rating: 88,
    studio: 'Firaxis Games',
    emoji: '🛸',
  ),
];

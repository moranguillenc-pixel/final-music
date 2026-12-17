import 'package:flutter_test/flutter_test.dart';
import 'package:carlitos_music/models/track_item.dart';
import 'package:carlitos_music/services/lyrics_service.dart';
import 'package:carlitos_music/services/track_filter_service.dart';
import 'package:carlitos_music/theme/app_themes.dart';

void main() {
  test('All 21 Stitch character themes are registered', () {
    expect(appThemes.length, 21);
    expect(appThemes[AppThemeId.batman]?.name, 'Batman');
    expect(appThemes[AppThemeId.rainbowSix]?.name, 'Rainbow Six');
    expect(appThemes[AppThemeId.floresMarchitas]?.name, 'Flores Marchitas');
    expect(appThemes[AppThemeId.adaWong]?.name, 'Ada Wong');
    expect(appThemes[AppThemeId.goku]?.name, 'Goku UI');
    expect(appThemes[AppThemeId.farCry5]?.name, 'Far Cry Saga');
    expect(appThemes[AppThemeId.marin]?.name, 'Marin Kitagawa');
    expect(appThemes[AppThemeId.zoey]?.name, 'Zoey HUNTR/X');
    expect(appThemes[AppThemeId.nick]?.name, 'Nick L4D2');
    expect(appThemes[AppThemeId.alya]?.name, 'Alya Kujou');
    expect(appThemes[AppThemeId.patrickJane]?.name, 'Patrick Jane');
    expect(appThemes[AppThemeId.haimiya]?.name, 'Mio Haimiya');
    expect(appThemes[AppThemeId.shinHaein]?.name, 'Shin Hae-In');
    expect(appThemes[AppThemeId.akane]?.name, 'Akane Hououji');
    expect(appThemes[AppThemeId.waguri]?.name, 'Kaoruko Waguri');
    final stitchThemes = appThemes.values.where((t) => t.isStitchTheme).toList();
    expect(stitchThemes.length, 21);
  });

  test('LyricsService.sanitizeMetadata cleans Topic, VEVO, tags, ft. and Artist - Song', () {
    final m1 = LyricsService.sanitizeMetadata(
      "Don't Stop The Party (Official Video) ft. TJR [HD]",
      'Pitbull - Topic',
    );
    expect(m1.artist, 'Pitbull');
    expect(m1.title, "Don't Stop The Party");

    final m2 = LyricsService.sanitizeMetadata(
      'Shakira - Rabiosa (Lyrics) feat. El Cata',
      'shakiraVEVO',
    );
    expect(m2.artist, 'shakira');
    expect(m2.splitArtist, 'Shakira');
    expect(m2.splitTitle, 'Rabiosa');

    final m3 = LyricsService.sanitizeMetadata(
      'Mi Corazón Está Llorándote (Audio) (Letra)',
      'Corazón Serrano Oficial',
    );
    expect(m3.artist, 'Corazón Serrano');
    expect(m3.title, 'Mi Corazón Está Llorándote');
  });

  test('LyricsService filters generic artists and extracts feat/collab hints', () {
    final m1 = LyricsService.sanitizeMetadata(
      'Starships (Official Video) ft. Rihanna & Nicki Minaj',
      'Various Artists',
    );
    expect(m1.artist, '');
    expect(m1.artistHints, containsAll(['Rihanna', 'Nicki Minaj']));

    final m2 = LyricsService.sanitizeMetadata('Some Song', 'Topic');
    expect(m2.artist, '');
    expect(m2.artistHints, isEmpty);

    final m3 = LyricsService.sanitizeMetadata('El Baile', 'YouTube Music');
    expect(m3.artist, '');
    expect(m3.artistHints, isEmpty);
  });

  test('LyricsService /search rejects duration diff > 25s and artist mismatches, prefers <= 8s', () {
    final meta = LyricsService.sanitizeMetadata('Starships', 'Nicki Minaj');
    // Wrong artist even with exact duration -> rejected; diff > 25s -> rejected
    final rejected = LyricsService.pickBestLrclibMatchForTest(
      meta: meta,
      durationSec: 210,
      results: [
        {
          'trackName': 'Starships',
          'artistName': 'Kidz Bop Kids',
          'duration': 210,
          'syncedLyrics': '[00:01.00] wrong',
        },
        {
          'trackName': 'Starships',
          'artistName': 'Nicki Minaj',
          'duration': 245,
          'syncedLyrics': '[00:01.00] too long',
        },
      ],
    );
    expect(rejected, isNull);

    // Matching artist + title within 15s (e.g. YouTube video intro) -> accepted
    final introMatch = LyricsService.pickBestLrclibMatchForTest(
      meta: meta,
      durationSec: 210,
      results: [
        {
          'trackName': 'Starships',
          'artistName': 'Nicki Minaj',
          'duration': 225,
          'syncedLyrics': '[00:05.00] Let us go to the beach',
        },
      ],
    );
    expect(introMatch, '[00:05.00] Let us go to the beach');

    // Generic artist without hints in title -> returns null (never guesses)
    final noHintsMeta = LyricsService.sanitizeMetadata('Starships', 'YouTube Music');
    expect(
      LyricsService.pickBestLrclibMatchForTest(
        meta: noHintsMeta,
        durationSec: 210,
        results: [
          {
            'trackName': 'Starships',
            'artistName': 'Nicki Minaj',
            'duration': 210,
            'syncedLyrics': '[00:01.00] match',
          },
        ],
      ),
      isNull,
    );

    // Matching artist + <= 8s diff -> picks synced match
    final picked = LyricsService.pickBestLrclibMatchForTest(
      meta: meta,
      durationSec: 210,
      results: [
        {
          'trackName': 'Starships',
          'artistName': 'Kidz Bop Kids',
          'duration': 210,
          'syncedLyrics': '[00:01.00] wrong',
        },
        {
          'trackName': 'Starships',
          'artistName': 'Nicki Minaj',
          'duration': 214,
          'syncedLyrics': '[00:05.00] Let us go to the beach',
        },
      ],
    );
    expect(picked, '[00:05.00] Let us go to the beach');
  });

  test('LyricsService strips (En Vivo) and live tags from titles', () {
    final m = LyricsService.sanitizeMetadata(
      'Yo Lo Quería (En Vivo)',
      'Marisol Y La Magia del Norte',
    );
    expect(m.title, 'Yo Lo Quería');
    expect(m.artist, 'Marisol Y La Magia del Norte');
  });

  test('TrackFilterService filters by accent-insensitive query, artist, genre and duration', () {
    const tracks = [
      TrackItem(
        videoId: '9bNWCtkDLcg',
        title: 'Sedúcela',
        artist: 'Grupo 5 - Topic',
        durationSeconds: 193,
        thumbnailUrl: '',
        position: 0,
      ),
      TrackItem(
        videoId: 'DiTd771WumE',
        title: 'APT.',
        artist: 'ROSÉ - Topic',
        durationSeconds: 170,
        thumbnailUrl: '',
        position: 1,
      ),
      TrackItem(
        videoId: 'abc12345678',
        title: 'Bling-Bang-Bang-Born (Spanish Cover)',
        artist: 'Tricker',
        durationSeconds: 315,
        thumbnailUrl: '',
        position: 2,
      ),
    ];

    // Accent-insensitive search
    final qRes = TrackFilterService.applyFilter(
      tracks,
      const PlaylistFilterState(query: 'seducela grupo'),
    );
    expect(qRes.map((t) => t.videoId), ['9bNWCtkDLcg']);

    // Genre inference + manual override
    expect(TrackFilterService.inferGenre(tracks[0]), 'Cumbia / Salsa');
    expect(TrackFilterService.inferGenre(tracks[1]), 'K-Pop');
    expect(TrackFilterService.inferGenre(tracks[2]), 'Anime / J-Pop');
    expect(
      TrackFilterService.inferGenre(tracks[0], customGenres: {'9bNWCtkDLcg': 'Baladas'}),
      'Baladas',
    );

    // Duration filter (< 3 min)
    final shortRes = TrackFilterService.applyFilter(
      tracks,
      const PlaylistFilterState(duration: DurationFilter.shortUnder3m),
    );
    expect(shortRes.map((t) => t.videoId), ['DiTd771WumE']);
  });
}

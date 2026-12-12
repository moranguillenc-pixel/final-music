import 'package:flutter_test/flutter_test.dart';
import 'package:carlitos_music/services/lyrics_service.dart';
import 'package:carlitos_music/theme/app_themes.dart';

void main() {
  test('All 12 Stitch character themes are registered', () {
    expect(appThemes.length, 12);
    expect(appThemes[AppThemeId.batman]?.name, 'Batman');
    expect(appThemes[AppThemeId.rainbowSix]?.name, 'Rainbow Six');
    expect(appThemes[AppThemeId.floresMarchitas]?.name, 'Flores Marchitas');
    expect(appThemes[AppThemeId.adaWong]?.name, 'Ada Wong');
    expect(appThemes[AppThemeId.goku]?.name, 'Goku UI');
    expect(appThemes[AppThemeId.farCry5]?.name, 'Far Cry Saga');
    final stitchThemes = appThemes.values.where((t) => t.isStitchTheme).toList();
    expect(stitchThemes.length, 12);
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

  test('LyricsService /search rejects duration diff > 8s and artist mismatches', () {
    final meta = LyricsService.sanitizeMetadata('Starships', 'Nicki Minaj');
    // Wrong artist even with exact duration -> rejected; diff > 8s -> rejected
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
          'duration': 225,
          'syncedLyrics': '[00:01.00] too long',
        },
      ],
    );
    expect(rejected, isNull);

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
}

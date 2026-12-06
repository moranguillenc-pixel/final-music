import 'package:flutter_test/flutter_test.dart';
import 'package:carlitos_music/services/lyrics_service.dart';
import 'package:carlitos_music/theme/app_themes.dart';

void main() {
  test('All 14 character and design themes are registered', () {
    expect(appThemes.length, 14);
    expect(appThemes[AppThemeId.normal]?.name, 'Obsidian Audio');
    expect(appThemes[AppThemeId.rainbowSix]?.name, 'Zofia (R6)');
    expect(appThemes[AppThemeId.floresMarchitas]?.name, 'Flores Marchitas');
    expect(appThemes[AppThemeId.adaWong]?.name, 'Ada Wong');
    expect(appThemes[AppThemeId.goku]?.name, 'Goku UI');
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
}

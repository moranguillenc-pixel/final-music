import 'package:flutter_test/flutter_test.dart';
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
}

import '../models/track_item.dart';

enum DurationFilter {
  all,
  shortUnder3m,
  medium3to5m,
  longOver5m;

  String get label => switch (this) {
        DurationFilter.all => 'Cualquiera',
        DurationFilter.shortUnder3m => '< 3 min',
        DurationFilter.medium3to5m => '3 – 5 min',
        DurationFilter.longOver5m => '> 5 min',
      };
}

enum AvailabilityFilter {
  all,
  downloaded,
  streaming,
  syncedLyrics;

  String get label => switch (this) {
        AvailabilityFilter.all => 'Todas',
        AvailabilityFilter.downloaded => 'Descargadas',
        AvailabilityFilter.streaming => 'Sin descargar',
        AvailabilityFilter.syncedLyrics => 'Con letra [mm:ss]',
      };
}

class ArtistFacet {
  final String name;
  final int count;

  const ArtistFacet({required this.name, required this.count});
}

class PlaylistFilterState {
  final String query;
  final String? artist;
  final String? genre;
  final DurationFilter duration;
  final AvailabilityFilter availability;

  const PlaylistFilterState({
    this.query = '',
    this.artist,
    this.genre,
    this.duration = DurationFilter.all,
    this.availability = AvailabilityFilter.all,
  });

  bool get hasFacetFilters =>
      artist != null ||
      genre != null ||
      duration != DurationFilter.all ||
      availability != AvailabilityFilter.all;

  bool get hasAnyFilter => query.trim().isNotEmpty || hasFacetFilters;

  int get activeFacetCount {
    var n = 0;
    if (artist != null) n++;
    if (genre != null) n++;
    if (duration != DurationFilter.all) n++;
    if (availability != AvailabilityFilter.all) n++;
    return n;
  }

  PlaylistFilterState copyWith({
    String? query,
    String? artist,
    bool clearArtist = false,
    String? genre,
    bool clearGenre = false,
    DurationFilter? duration,
    AvailabilityFilter? availability,
  }) {
    return PlaylistFilterState(
      query: query ?? this.query,
      artist: clearArtist ? null : (artist ?? this.artist),
      genre: clearGenre ? null : (genre ?? this.genre),
      duration: duration ?? this.duration,
      availability: availability ?? this.availability,
    );
  }

  PlaylistFilterState clearFacets() => PlaylistFilterState(query: query);
}

class TrackFilterService {
  static const List<String> allGenres = [
    'Cumbia / Salsa',
    'Anime / J-Pop',
    'K-Pop',
    'Pop / Dance',
    'Rock / Urbano',
    'Baladas',
    'Soundtracks',
    'Otros',
  ];

  static final _cumbiaSalsaRe = RegExp(
    r'\b(cumbia|salsa|chicha|huayno|merengue|bachata|vallenato|'
    r'grupo\s*5|marisol|corazon\s*serrano|agua\s*marina|armonia\s*10|'
    r'hermanos\s*yaipen|hnos\s*chaponay|caribeños|caribenos|binomio|'
    r'celia\s*cruz|hector\s*lavoe|marc\s*anthony|willie\s*colon|'
    r'frankie\s*ruiz|jerry\s*rivera|gilberto\s*santa\s*rosa|ruben\s*blades|'
    r'joe\s*arroyo|sonora|los\s*mirlos|puro\s*sentimiento|la\s*unica\s*tropical|'
    r'papillon|diosdado|dilbert|tony\s*rosado|axe\s*bahia|banda\s*zeta|'
    r'afrodisiaco|alberto\s*beltran|orquesta|niche|gran\s*combo|adolescentes)\b',
    caseSensitive: false,
  );

  static final _animeJpopRe = RegExp(
    r'[\u3040-\u30FF\u4E00-\u9FFF]|'
    r'\b(anime|opening|ending|op\s*\d+|ed\s*\d+|j-?pop|vocaloid|hatsune\s*miku|'
    r'yoasobi|ado|lisa|kenshi\s*yonezu|creepy\s*nuts|radwimps|aimyon|'
    r'roshidere|dragon\s*ball|naruto|one\s*piece|bleach|demon\s*slayer|'
    r'kimetsu|jujutsu|attack\s*on\s*titan|shingeki|digimon|pokemon|'
    r'solo\s*leveling|chainsaw\s*man|oshi\s*no\s*ko|spy\s*x\s*family|'
    r'takayoshi\s*tanimoto|fandub|cover\s*espanol|spanish\s*cover|miree|tricker)\b',
    caseSensitive: false,
  );

  static final _kpopRe = RegExp(
    r'[\uAC00-\uD7AF]|'
    r'\b(k-?pop|blackpink|bts|twice|rose|jennie|lisa\s*lalisa|jisoo|'
    r'g-?idle|hwasa|mamamoo|newjeans|stray\s*kids|exo|psy|katseye|'
    r'ive|le\s*sserafim|aespa|itzy|red\s*velvet|seventeen|enhypen|'
    r'bigbang|2ne1|gangnam|queencard|pink\s*venom|ddu-?du|apt\.?)\b',
    caseSensitive: false,
  );

  static final _soundtrackRe = RegExp(
    r'\b(soundtrack|ost|my\s*little\s*pony|equestria\s*girls|disney|'
    r'frozen|aladdin|aladdín|miraculous|ladybug|hazbin|helluva|'
    r'demon\s*hunters|encanto|moana|coco|shrek|barbie|afhs|'
    r'al\s*fondo\s*hay\s*sitio|captain\s*tsubasa|supercampeones|theme\s*song)\b',
    caseSensitive: false,
  );

  static final _rockUrbanoRe = RegExp(
    r'\b(rock|metal|punk|reggaeton|regueton|trap|rap|hip\s*hop|urbano|'
    r'bad\s*bunny|daddy\s*yankee|don\s*omar|maluma|feid|karol\s*g|'
    r'j\s*balvin|ozuna|anuel|rauw|wisin|yandel|arcangel|nicky\s*jam|'
    r'molotov|queen|ac\/dc|linkin\s*park|nirvana|metallica|guns\s*n|'
    r'soda\s*stereo|enanitos\s*verdes|heroes\s*del\s*silencio|mana|'
    r'caifanes|rata\s*blanca|mago\s*de\s*oz|imagine\s*dragons|coldplay|'
    r'eminem|piter-?g|cuarteto\s*de\s*nos|calle\s*13|residente)\b',
    caseSensitive: false,
  );

  static final _baladasRe = RegExp(
    r'\b(balada|romantica|bolero|jose\s*jose|luis\s*miguel|juan\s*gabriel|'
    r'camilo\s*sesto|roberto\s*carlos|sin\s*bandera|camila|reik|'
    r'jesse\s*&\s*joy|chayanne|ricardo\s*arjona|franco\s*de\s*vita|'
    r'alejandro\s*sanz|laura\s*pausini|marco\s*antonio\s*solis|'
    r'cristian\s*castro|enrique\s*iglesias|ha\*ash|morat|rio\s*roma|'
    r'yuridia|natalia\s*lafourcade|mon\s*laferte|julion|paulo\s*londra)\b',
    caseSensitive: false,
  );

  static final _popDanceRe = RegExp(
    r'\b(pop|dance|edm|electro|house|disco|synth|lady\s*gaga|pitbull|'
    r'david\s*guetta|calvin\s*harris|rihanna|bruno\s*mars|michael\s*jackson|'
    r'maroon\s*5|dua\s*lipa|shakira|katy\s*perry|taylor\s*swift|adele|'
    r'the\s*weeknd|justin\s*bieber|ariana\s*grande|billie\s*eilish|'
    r'avicii|alan\s*walker|marshmello|daft\s*punk|kesha|flo\s*rida|'
    r'jason\s*mraz|passenger|jacksons|nicki\s*minaj|alexandra\s*stan|'
    r'selena\s*gomez|miley\s*cyrus|ed\s*sheeran|olivia\s*rodrigo|'
    r'sabrina\s*carpenter|doja\s*cat|sia|ellie\s*goulding|one\s*direction)\b',
    caseSensitive: false,
  );

  /// Accent-insensitive, punctuation-tolerant normalization for fast search.
  static String normalizeText(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'[áàäâã]'), 'a')
        .replaceAll(RegExp(r'[éèëê]'), 'e')
        .replaceAll(RegExp(r'[íìïî]'), 'i')
        .replaceAll(RegExp(r'[óòöôõ]'), 'o')
        .replaceAll(RegExp(r'[úùüû]'), 'u')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Cleans channel suffixes ("- Topic", "VEVO", "Oficial") for artist grouping.
  static String cleanArtistName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'\s*-\s*Topic\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\bVEVO\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\b(Official|Oficial)\s*(Channel|Canal)?\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty || cleaned.toLowerCase() == 'youtube music') {
      return 'Sin artista';
    }
    return cleaned;
  }

  /// Infers a musical genre locally (0 quota, instant), honoring manual overrides.
  static String inferGenre(
    TrackItem track, {
    Map<String, String> customGenres = const {},
  }) {
    final override = customGenres[track.videoId];
    if (override != null && override.isNotEmpty) return override;

    final raw = '${track.title} ${track.artist}';
    final norm = normalizeText(raw);

    if (_kpopRe.hasMatch(raw) || _kpopRe.hasMatch(norm)) return 'K-Pop';
    if (_cumbiaSalsaRe.hasMatch(norm)) return 'Cumbia / Salsa';
    if (_soundtrackRe.hasMatch(norm)) return 'Soundtracks';
    if (_animeJpopRe.hasMatch(raw) || _animeJpopRe.hasMatch(norm)) {
      return 'Anime / J-Pop';
    }
    if (_rockUrbanoRe.hasMatch(norm)) return 'Rock / Urbano';
    if (_baladasRe.hasMatch(norm)) return 'Baladas';
    if (_popDanceRe.hasMatch(norm)) return 'Pop / Dance';
    return 'Otros';
  }

  /// Extracts grouped artists sorted by track count DESC, then alphabetically.
  static List<ArtistFacet> extractArtists(List<TrackItem> tracks) {
    final counts = <String, int>{};
    final display = <String, String>{};
    for (final t in tracks) {
      final clean = cleanArtistName(t.artist);
      final key = normalizeText(clean);
      counts[key] = (counts[key] ?? 0) + 1;
      display.putIfAbsent(key, () => clean);
    }
    final list = counts.entries
        .map((e) => ArtistFacet(name: display[e.key]!, count: e.value))
        .toList();
    list.sort((a, b) {
      final cmp = b.count.compareTo(a.count);
      if (cmp != 0) return cmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  /// Computes track counts for each genre category.
  static Map<String, int> extractGenreCounts(
    List<TrackItem> tracks, {
    Map<String, String> customGenres = const {},
  }) {
    final counts = <String, int>{for (final g in allGenres) g: 0};
    for (final t in tracks) {
      final g = inferGenre(t, customGenres: customGenres);
      counts[g] = (counts[g] ?? 0) + 1;
    }
    return counts;
  }

  /// Applies multi-token accent-insensitive search + artist/genre/duration/status facets.
  static List<TrackItem> applyFilter(
    List<TrackItem> tracks,
    PlaylistFilterState filter, {
    Map<String, String> customGenres = const {},
    Set<String> syncedLyricsIds = const {},
  }) {
    if (!filter.hasAnyFilter) return tracks;

    final normQuery = normalizeText(filter.query);
    final tokens = normQuery.isEmpty
        ? const <String>[]
        : normQuery.split(' ').where((w) => w.isNotEmpty).toList();
    final normArtist =
        filter.artist != null ? normalizeText(filter.artist!) : null;

    return tracks.where((t) {
      if (normArtist != null) {
        final trackArtistNorm = normalizeText(cleanArtistName(t.artist));
        if (trackArtistNorm != normArtist) return false;
      }

      if (filter.genre != null) {
        final g = inferGenre(t, customGenres: customGenres);
        if (g != filter.genre) return false;
      }

      switch (filter.duration) {
        case DurationFilter.all:
          break;
        case DurationFilter.shortUnder3m:
          if (t.durationSeconds <= 0 || t.durationSeconds >= 180) return false;
          break;
        case DurationFilter.medium3to5m:
          if (t.durationSeconds < 180 || t.durationSeconds > 300) return false;
          break;
        case DurationFilter.longOver5m:
          if (t.durationSeconds <= 300) return false;
          break;
      }

      switch (filter.availability) {
        case AvailabilityFilter.all:
          break;
        case AvailabilityFilter.downloaded:
          if (!t.isDownloaded) return false;
          break;
        case AvailabilityFilter.streaming:
          if (t.isDownloaded) return false;
          break;
        case AvailabilityFilter.syncedLyrics:
          if (!syncedLyricsIds.contains(t.videoId)) return false;
          break;
      }

      if (tokens.isNotEmpty) {
        final haystack =
            '${normalizeText(t.title)} ${normalizeText(t.artist)} ${t.videoId.toLowerCase()}';
        for (final tok in tokens) {
          if (!haystack.contains(tok)) return false;
        }
      }

      return true;
    }).toList();
  }
}

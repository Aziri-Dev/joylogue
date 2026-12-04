// Allowlists ported from ../../../../constants/game-genres.ts and
// ../../../../constants/game-platforms.ts. Only these ids/slugs are accepted.

/** The 23 IGDB genre ids the app can browse. */
export const GENRE_IDS: ReadonlySet<number> = new Set([
  2,
  4,
  5,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
  16,
  24,
  25,
  26,
  30,
  31,
  32,
  33,
  34,
  35,
  36,
]);

/** Platform slug → IGDB platform ids (featured groups + individual platforms). */
export const PLATFORM_IDS: Readonly<Record<string, readonly number[]>> = {
  // Featured groups
  "playstation": [167, 48, 9, 8, 7, 38, 46],
  "xbox": [169, 49, 12, 11],
  "pc": [6, 14, 3, 92],
  "nintendo": [130, 41, 5, 21, 4, 37, 20, 24, 22, 33, 19, 18],
  "mobile": [39, 34],
  "retro": [4, 18, 19, 22, 24, 33, 29, 32, 23, 35, 59, 52, 16, 15, 50, 80],
  // PlayStation
  "playstation-5": [167],
  "playstation-4": [48],
  "playstation-3": [9],
  "playstation-2": [8],
  "playstation-original": [7],
  "playstation-portable": [38],
  "playstation-vita": [46],
  // Xbox
  "xbox-series": [169],
  "xbox-one": [49],
  "xbox-360": [12],
  "xbox-original": [11],
  // Nintendo
  "nintendo-switch": [130],
  "nintendo-wii-u": [41],
  "nintendo-wii": [5],
  "nintendo-gamecube": [21],
  "nintendo-64": [4],
  "nintendo-3ds": [37],
  "nintendo-ds": [20],
  "game-boy-advance": [24],
  "game-boy-color": [22],
  "game-boy": [33],
  "super-nintendo": [19],
  "nintendo-entertainment-system": [18],
  // PC & Mobile
  "windows": [6],
  "mac": [14],
  "linux": [3],
  "steamos": [92],
  "ios": [39],
  "android": [34],
  "web-browser": [82],
  // Sega & Retro
  "dreamcast": [23],
  "sega-saturn": [32],
  "sega-genesis": [29],
  "sega-cd": [78],
  "sega-32x": [30],
  "game-gear": [35],
  "atari-2600": [59],
  "atari-7800": [60],
  "arcade": [52],
  "neo-geo": [80],
  "3do": [50],
  "amiga": [16],
  "commodore-64": [15],
};

export function isGenreId(value: number): boolean {
  return GENRE_IDS.has(value);
}

export function platformIdsForSlug(slug: string): readonly number[] | null {
  return Object.hasOwn(PLATFORM_IDS, slug) ? PLATFORM_IDS[slug] : null;
}

// Normalizers that return the same JSON shapes as ../../../../lib/igdb.ts
// (GameSearchResult, GameRecommendation, GamePlaytime). Ported from
// ../../../../server/igdb.ts.

export type IgdbGame = {
  artworks?: { height?: number; url?: string; width?: number }[];
  id: number;
  name: string;
  slug?: string;
  summary?: string;
  first_release_date?: number;
  cover?: { url?: string };
  platforms?: { id?: number; name: string }[];
  genres?: { id?: number; name: string }[];
  game_modes?: { id?: number; name: string }[];
  similar_games?: IgdbGame[];
  screenshots?: { id?: number; url?: string }[];
  videos?: { id?: number; name?: string; video_id?: string }[];
  involved_companies?: {
    company?: { name?: string };
    developer?: boolean;
    publisher?: boolean;
  }[];
  websites?: { type?: { type?: string }; url?: string }[];
};

export type IgdbGameTimeToBeat = {
  completely?: number;
  count?: number;
  game_id: number;
  hastily?: number;
  normally?: number;
};

export type GameWebsite = { type: string; url: string };

export type EstimatedPlaytime = {
  completionistSeconds: number | null;
  mainPlusExtrasSeconds: number | null;
  mainStorySeconds: number | null;
  submissions: number;
};

export type GameSearchResult = {
  id: number;
  name: string;
  slug: string | null;
  summary: string | null;
  releaseDate: string | null;
  coverUrl: string | null;
  platforms: string[];
  genres: string[];
  gameModes: string[];
  screenshots: string[];
  trailerUrl: string | null;
  trailerVideoId: string | null;
  developers: string[];
  publishers: string[];
  websites: GameWebsite[];
  estimatedPlaytime?: EstimatedPlaytime | null;
};

export type GameRecommendation = GameSearchResult & { artworkUrl: string | null };

export type GamePlaytime = EstimatedPlaytime & { gameId: number };

export function toImageUrl(url: string | undefined, size: string): string | null {
  if (!url) return null;
  const normalized = url.startsWith("//") ? `https:${url}` : url;
  return normalized.replace("t_thumb", size);
}

function uniqueCompanyNames(
  companies: IgdbGame["involved_companies"],
  role: "developer" | "publisher",
): string[] {
  const names = companies
    ?.filter((company) => company[role] && company.company?.name)
    .map((company) => company.company?.name)
    .filter((name): name is string => Boolean(name)) ?? [];
  return Array.from(new Set(names));
}

export function normalizeWebsites(websites: IgdbGame["websites"]): GameWebsite[] {
  const seen = new Set<string>();
  return websites?.flatMap((website) => {
    if (!website.url) return [];
    try {
      const url = new URL(website.url);
      if (url.protocol !== "https:" && url.protocol !== "http:") return [];
      if (seen.has(url.href)) return [];
      seen.add(url.href);
      return [{ type: website.type?.type?.toLowerCase() ?? "website", url: url.href }];
    } catch {
      return [];
    }
  }) ?? [];
}

export function normalizeGame(game: IgdbGame): GameSearchResult {
  const videoId = game.videos?.[0]?.video_id ?? null;
  return {
    id: game.id,
    name: game.name,
    slug: game.slug ?? null,
    summary: game.summary ?? null,
    releaseDate: game.first_release_date
      ? new Date(game.first_release_date * 1000).toISOString().slice(0, 10)
      : null,
    coverUrl: toImageUrl(game.cover?.url, "t_cover_big"),
    platforms: game.platforms?.map((platform) => platform.name) ?? [],
    genres: game.genres?.map((genre) => genre.name) ?? [],
    gameModes: game.game_modes?.map((mode) => mode.name) ?? [],
    screenshots: game.screenshots
      ?.map((screenshot) => toImageUrl(screenshot.url, "t_screenshot_big"))
      .filter((url): url is string => Boolean(url)) ?? [],
    trailerUrl: videoId ? `https://www.youtube.com/watch?v=${videoId}` : null,
    trailerVideoId: videoId,
    developers: uniqueCompanyNames(game.involved_companies, "developer"),
    publishers: uniqueCompanyNames(game.involved_companies, "publisher"),
    websites: normalizeWebsites(game.websites),
  };
}

export function normalizeRecommendation(game: IgdbGame): GameRecommendation {
  const landscape = game.artworks
    ?.filter((artwork) =>
      artwork.url && artwork.width && artwork.height && artwork.width > artwork.height
    )
    .sort((left, right) =>
      (right.width ?? 0) * (right.height ?? 0) - (left.width ?? 0) * (left.height ?? 0)
    )[0];
  const artworkUrl = landscape?.url
    ? toImageUrl(landscape.url, "t_720p")
    : toImageUrl(game.screenshots?.[0]?.url, "t_screenshot_big");
  return { ...normalizeGame(game), artworkUrl };
}

export function normalizePlaytime(record: IgdbGameTimeToBeat): GamePlaytime {
  return {
    completionistSeconds: record.completely || null,
    gameId: record.game_id,
    mainPlusExtrasSeconds: record.normally || null,
    mainStorySeconds: record.hastily || null,
    submissions: record.count ?? 0,
  };
}

/** Detail playtime: `null` unless at least one estimate exists. */
export function normalizeEstimatedPlaytime(
  record: IgdbGameTimeToBeat | undefined,
): EstimatedPlaytime | null {
  if (!record || !(record.hastily || record.normally || record.completely)) return null;
  const { gameId: _gameId, ...estimate } = normalizePlaytime(record);
  return estimate;
}

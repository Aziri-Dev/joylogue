import Foundation

nonisolated extension Game {
    init(dto: GameDTO) {
        self.init(
            id: dto.id,
            name: dto.name,
            slug: dto.slug,
            summary: dto.summary,
            releaseDate: dto.releaseDay,
            coverURL: dto.coverUrl,
            platforms: dto.platforms,
            genres: dto.genres,
            gameModes: dto.gameModes
        )
    }
}

nonisolated extension GameDetail {
    init(dto: GameDTO) {
        self.init(
            game: Game(dto: dto),
            screenshots: dto.screenshots ?? [],
            trailerURL: dto.trailerUrl,
            trailerVideoID: dto.trailerVideoId,
            developers: dto.developers ?? [],
            publishers: dto.publishers ?? [],
            websites: (dto.websites ?? []).map { Website(type: $0.type, url: $0.url) },
            playtime: dto.estimatedPlaytime.map {
                Playtime(
                    mainStory: $0.mainStorySeconds.map { .seconds($0) },
                    mainPlusExtras: $0.mainPlusExtrasSeconds.map { .seconds($0) },
                    completionist: $0.completionistSeconds.map { .seconds($0) },
                    submissions: $0.submissions
                )
            }
        )
    }
}

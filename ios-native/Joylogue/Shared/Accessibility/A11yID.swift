/// Accessibility identifiers used by UI tests (plan §3.6). Never shown to users.
enum A11yID {
    enum Root {
        static let tabView = "root.tabView"
        static let offlineBanner = "root.offlineBanner"
        static let toast = "root.toast"
    }

    enum Home {
        static let screen = "home.screen"
        static let emptyState = "home.emptyState"
        static let searchButton = "home.emptyState.search"
        static let settingsButton = "home.settings"
        static let addLinkButton = "home.addLink"
        static let badgesButton = "home.badges"
        static let pick = "home.pick"
        static let pickTitle = "home.pick.title"
        static let pickCover = "home.pick.cover"
        static let startPlaying = "home.pick.start"
        static let shuffle = "home.pick.shuffle"
        static let gettingStarted = "home.gettingStarted"
        static let gettingStartedHide = "home.gettingStarted.hide"
        static func gettingStartedStep(_ index: Int) -> String { "home.gettingStarted.step.\(index)" }
        static let recommendation = "home.recommendation"
        static let recommendationAdd = "home.recommendation.add"
        static func rail(_ id: String) -> String { "home.rail.\(id)" }
        static func railSeeAll(_ id: String) -> String { "home.rail.\(id).seeAll" }
        static func railItem(_ id: String, _ gameID: Int) -> String { "home.rail.\(id).\(gameID)" }
    }

    enum Feed {
        static let screen = "feed.screen"
        static let list = "feed.list"
        static func row(_ gameID: Int) -> String { "feed.row.\(gameID)" }
    }

    enum Backlog {
        static let emptyState = "backlog.emptyState"
        static let searchButton = "backlog.emptyState.search"
        static let screen = "backlog.screen"
        static let playingNow = "backlog.playingNow"
        static let playingNowSeeAll = "backlog.playingNow.seeAll"
        static let allGames = "backlog.allGames"
        static func playingCard(_ gameID: Int) -> String { "backlog.playing.\(gameID)" }
        static func playingProgress(_ gameID: Int) -> String { "backlog.playing.\(gameID).progress" }
        static func statusCard(_ status: BacklogStatus) -> String { "backlog.status.\(status.rawValue)" }
    }

    enum Collection {
        static let screen = "collection.screen"
        static let viewMenu = "collection.viewMenu"
        static let filterMenu = "collection.filterMenu"
        static let sortMenu = "collection.sortMenu"
        static let editButton = "collection.edit"
        static let shareButton = "collection.share"
        static let emptyState = "collection.emptyState"
        static func item(_ gameID: Int) -> String { "collection.item.\(gameID)" }
        static func delete(_ gameID: Int) -> String { "collection.item.\(gameID).delete" }
    }

    enum Search {
        static let emptyState = "search.emptyState"
        static let sourceBanner = "search.sourceBanner"
        static let clearSource = "search.sourceBanner.clear"
        static let results = "search.results"
        static let filterMenu = "search.filterMenu"
        static let loadMore = "search.loadMore"
        static func row(_ gameID: Int) -> String { "search.row.\(gameID)" }
        static func add(_ gameID: Int) -> String { "search.row.\(gameID).add" }
    }

    enum GameDetail {
        static let screen = "detail.screen"
        static let saveButton = "detail.save"
        static let statusMenu = "detail.statusMenu"
        static let rateButton = "detail.rate"
        static let progressCard = "detail.progress"
        static let updateProgress = "detail.progress.update"
        static let sourceRow = "detail.source"
        static let readMore = "detail.description.readMore"
        static let removeButton = "detail.remove"
        static let confirmRemove = "detail.remove.confirm"
        static let playtime = "detail.playtime"
        static let links = "detail.links"
        static func link(_ host: String) -> String { "detail.link.\(host)" }
        static let screenshots = "detail.screenshots"
        static func screenshot(_ index: Int) -> String { "detail.screenshot.\(index)" }
        static let trailer = "detail.trailer"
        static let shareButton = "detail.share"
    }

    enum AddGame {
        static let screen = "addGame.screen"
        static let field = "addGame.field"
        static let paste = "addGame.paste"
        static let find = "addGame.find"
        static let error = "addGame.error"
        static let resolving = "addGame.resolving"
        static let result = "addGame.result"
        static let matchTitle = "addGame.match.title"
        static let add = "addGame.add"
        static let details = "addGame.details"
        static let back = "addGame.back"
        static let searchInstead = "addGame.searchInstead"
        static let reset = "addGame.reset"
        static func candidate(_ gameID: Int) -> String { "addGame.candidate.\(gameID)" }
    }

    enum Badges {
        static let screen = "badges.screen"
        static let detail = "badges.detail"
        static let progress = "badges.detail.progress"
        static let reveal = "badges.reveal"
        static let revealTitle = "badges.reveal.title"
        static let revealDone = "badges.reveal.done"
        static let revealSeeAll = "badges.reveal.seeAll"
        static func row(_ badge: BadgeID) -> String { "badges.row.\(badge.rawValue)" }
    }

    enum ScreenshotViewer {
        static let screen = "screenshots.viewer"
        static let close = "screenshots.close"
        static let previous = "screenshots.previous"
        static let next = "screenshots.next"
        static let position = "screenshots.position"
    }

    enum Progress {
        static let sheet = "progress.sheet"
        static let arc = "progress.arc"
        static let stepper = "progress.stepper"
        static let done = "progress.done"
    }

    enum Rating {
        static let sheet = "rating.sheet"
        static let control = "rating.control"
        static let remove = "rating.remove"
        static let done = "rating.done"
        static let cancel = "rating.cancel"
        static func star(_ index: Int) -> String { "rating.star.\(index)" }
    }

    enum Onboarding {
        static let screen = "onboarding.screen"
        static let skip = "onboarding.skip"
        static let `continue` = "onboarding.continue"
        static let start = "onboarding.start"
        static let back = "onboarding.back"
        static let progress = "onboarding.progress"
        static let search = "onboarding.search"
        static let finish = "onboarding.finish"
        static func step(_ step: OnboardingStep) -> String { "onboarding.step.\(step.rawValue)" }
        static func startingPoint(_ gameID: Int) -> String { "onboarding.startingPoint.\(gameID)" }
        static func result(_ gameID: Int) -> String { "onboarding.result.\(gameID)" }
        static func platform(_ preference: PlatformPreference) -> String { "onboarding.platform.\(preference.rawValue)" }
    }

    enum Browse {
        static let screen = "browse.screen"
        static let allPlatforms = "browse.allPlatforms"
        static let results = "browse.results"
        static let platformList = "browse.platformList"
        static func platform(_ slug: String) -> String { "browse.platform.\(slug)" }
        static func genre(_ id: Int) -> String { "browse.genre.\(id)" }
        static func row(_ gameID: Int) -> String { "browse.row.\(gameID)" }
    }

    enum Settings {
        static let screen = "settings.screen"
        static let language = "settings.language"
        static let rate = "settings.rate"
        static let feedback = "settings.feedback"
        static let showTips = "settings.showTips"
        static let reset = "settings.reset"
        static let confirmReset = "settings.reset.confirm"
        static let version = "settings.version"
        static func share(_ list: ShareList) -> String { "settings.share.\(list.id)" }
        static func platform(_ preference: PlatformPreference) -> String { "settings.platform.\(preference.rawValue)" }
        static func appearance(_ appearance: AppearancePreference) -> String { "settings.appearance.\(appearance.rawValue)" }
    }

    enum StateView {
        static let retry = "stateView.retry"
    }
}

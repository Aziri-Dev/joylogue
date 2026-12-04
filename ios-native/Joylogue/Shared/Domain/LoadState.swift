/// Drives skeleton, empty and error states the same way on every screen (plan §2.2).
nonisolated enum LoadState<Value> {
    case loading
    case loaded(Value)
    case empty
    case failed(UserFacingError)

    var value: Value? {
        if case .loaded(let value) = self { value } else { nil }
    }

    var isLoading: Bool {
        if case .loading = self { true } else { false }
    }

    var error: UserFacingError? {
        if case .failed(let error) = self { error } else { nil }
    }

    /// The same state with its loaded value transformed.
    func map<T>(_ transform: (Value) -> T) -> LoadState<T> {
        switch self {
        case .loading: .loading
        case .loaded(let value): .loaded(transform(value))
        case .empty: .empty
        case .failed(let error): .failed(error)
        }
    }
}

extension LoadState: Equatable where Value: Equatable {}
extension LoadState: Sendable where Value: Sendable {}

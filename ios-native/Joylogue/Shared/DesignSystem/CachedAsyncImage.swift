import SwiftUI

extension EnvironmentValues {
    /// The pipeline `CachedAsyncImage` loads through. `.disabled` under `-stubNetwork`.
    @Entry var imagePipeline: ImagePipeline = .default
}

/// `AsyncImage` replacement backed by `ImagePipeline`'s `URLCache` (works on iOS 26, where
/// `AsyncImage` has no cache control). Shows `placeholder` until the image arrives or on failure.
struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    let url: URL?
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder

    @Environment(\.imagePipeline) private var pipeline
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                content(Image(uiImage: image))
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url, pipeline.isEnabled else {
                image = nil
                return
            }
            image = try? await pipeline.image(for: url)
        }
    }
}

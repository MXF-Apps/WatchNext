import SwiftUI
import WatchNextCore

struct CachedArtworkView: View {
    let cacheKey: String?
    var refreshDate: Date? = nil
    @State private var data: Data?

    private struct LoadID: Hashable {
        let cacheKey: String?
        let refreshDate: Date?
    }

    var body: some View {
        Group {
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .accessibilityHidden(true)
            } else {
                Image(systemName: "film")
                    .resizable()
                    .scaledToFit()
                    .padding()
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: 56, height: 80)
        .background(.quaternary)
        .clipShape(.rect(cornerRadius: 8))
        .task(id: LoadID(cacheKey: cacheKey, refreshDate: refreshDate)) {
            guard let cacheKey else {
                data = nil
                return
            }
            data = await ArtworkDataStore.shared.data(for: cacheKey)
        }
    }
}

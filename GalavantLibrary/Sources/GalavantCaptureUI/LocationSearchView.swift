import MapPlacesKit
import GalavantPlaces
import SwiftUI

/// Correct (or supply) a captured place's location from the confirm sheet. The
/// automatic Apple Maps match is a best-effort guess — it can land on a junk hit
/// or, for pages with only a bare name (koancph.dk), come up empty — so the user
/// needs a way to search and pick the right place. Reuses the package's debounced
/// `MapPlaceSearchModel`/`MapPlaceSearchClient`; tapping a result applies it to the
/// capture draft and pops back. Internal to `GalavantCaptureUI` — `CaptureConfirmView`
/// pushes it.
struct LocationSearchView: View {
  @Bindable var model: CaptureModel
  @State private var search = MapPlaceSearchModel()
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    List(search.results) { result in
      Button {
        Task {
          guard let place = await search.resolve(result) else { return }
          model.useLocation(Place(place))
          dismiss()
        }
      } label: {
        VStack(alignment: .leading, spacing: 2) {
          Text(result.title)
          if !result.subtitle.isEmpty {
            Text(result.subtitle)
              .font(.footnote)
              .foregroundStyle(.secondary)
          }
        }
      }
      .buttonStyle(.plain)
    }
    .navigationTitle("Location")
    #if os(iOS)
      .navigationBarTitleDisplayMode(.inline)
    #endif
    .searchable(text: $search.query, prompt: "Search for the place")
    .overlay {
      if search.results.isEmpty {
        if search.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          ContentUnavailableView(
            "Search for a place", systemImage: "mappin.and.ellipse",
            description: Text("Find the place on Apple Maps to set its location.")
          )
        } else {
          ContentUnavailableView.search(text: search.query)
        }
      }
    }
  }
}

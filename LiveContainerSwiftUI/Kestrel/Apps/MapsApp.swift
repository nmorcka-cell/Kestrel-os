import SwiftUI
import MapKit

@available(iOS 26.0, *)
@MainActor
final class KLocation: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    func request() {
        manager.delegate = self
        manager.requestWhenInUseAuthorization()
    }
}

/// Maps: search places, see them on the map, look around, and get
/// directions in Apple's Maps.
@available(iOS 26.0, *)
struct KMapsApp: View {
    @StateObject private var location = KLocation()
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var query = ""
    @State private var results: [MKMapItem] = []
    @State private var selected: MKMapItem?
    @State private var style = 0
    @State private var route: MKRoute?

    var body: some View {
        Map(position: $position, selection: $selected) {
            UserAnnotation()
            ForEach(results, id: \.self) { item in
                Marker(item: item).tag(item)
            }
            if let route {
                MapPolyline(route).stroke(.blue, lineWidth: 6)
            }
        }
        .mapStyle(style == 0 ? .standard(elevation: .realistic) : (style == 1 ? .hybrid(elevation: .realistic) : .imagery(elevation: .realistic)))
        .mapControls {
            MapUserLocationButton()
            MapCompass()
            MapScaleView()
            MapPitchToggle()
        }
        .safeAreaInset(edge: .top) {
            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass")
                    TextField("Search Maps", text: $query)
                        .submitLabel(.search)
                        .onSubmit { Task { await search() } }
                }
                .padding(.horizontal, 16)
                .frame(height: 48)
                .kestrelGlass(Capsule(), interactive: true)
                Picker("Map", selection: $style) {
                    Image(systemName: "map").tag(0)
                    Image(systemName: "globe.americas").tag(1)
                    Image(systemName: "photo").tag(2)
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            if let selected {
                VStack(alignment: .leading, spacing: 8) {
                    Text(selected.name ?? "Place").font(.title3.bold())
                    if let address = selected.placemark.title {
                        Text(address).font(.subheadline).foregroundStyle(.secondary)
                    }
                    HStack {
                        Button("Route", systemImage: "car.fill") { Task { await directions(to: selected) } }
                            .buttonStyle(.glassProminent)
                        Button("Open in Maps", systemImage: "arrow.up.forward.app") { selected.openInMaps() }
                            .buttonStyle(.glass)
                        if let url = selected.url {
                            Link(destination: url) { Label("Website", systemImage: "safari") }
                                .buttonStyle(.glass)
                        }
                    }
                    if let route {
                        Text("\(Int(route.expectedTravelTime / 60)) min · \(Measurement(value: route.distance, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road)))")
                            .font(.headline)
                    }
                }
                .padding(18)
                .frame(maxWidth: 520, alignment: .leading)
                .kestrelGlass(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .padding()
            }
        }
        .onAppear { location.request() }
        .onChange(of: selected) { _, _ in route = nil }
    }

    private func search() async {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let response = try? await MKLocalSearch(request: request).start() {
            results = response.mapItems
            position = .automatic
            selected = results.first
        }
    }

    private func directions(to item: MKMapItem) async {
        let request = MKDirections.Request()
        request.source = MKMapItem.forCurrentLocation()
        request.destination = item
        if let response = try? await MKDirections(request: request).calculate() {
            route = response.routes.first
        }
    }
}

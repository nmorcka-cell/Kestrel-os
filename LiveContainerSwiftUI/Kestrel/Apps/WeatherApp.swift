import SwiftUI

/// Made-up weather. Each city's numbers come from its own seed and the date,
/// so they stay steady through the day and change from day to day.
@available(iOS 26.0, *)
enum WeatherData {
    struct City {
        let name: String
        let baseTemp: Int
        let seed: Int
    }

    struct Reading {
        let temp: Int
        let high: Int
        let low: Int
        let condition: String
        let symbol: String
    }

    static let cities: [City] = [
        City(name: "Skyhaven", baseTemp: 72, seed: 3),
        City(name: "Frostpeak", baseTemp: 28, seed: 11),
        City(name: "Dunewater", baseTemp: 95, seed: 7),
        City(name: "Rainmoor", baseTemp: 55, seed: 19),
        City(name: "Coral Bay", baseTemp: 82, seed: 23)
    ]

    private static let conditions: [(String, String)] = [
        ("Sunny", "sun.max.fill"),
        ("Partly Cloudy", "cloud.sun.fill"),
        ("Cloudy", "cloud.fill"),
        ("Rain", "cloud.rain.fill"),
        ("Thunderstorms", "cloud.bolt.rain.fill"),
        ("Snow", "cloud.snow.fill"),
        ("Windy", "wind")
    ]

    private static func noise(_ a: Int, _ b: Int) -> Int {
        var h = UInt64(truncatingIfNeeded: a &* 73856093 ^ b &* 19349663)
        h = (h ^ (h >> 13)) &* 1274126177
        return Int(h % 1000)
    }

    private static func dayNumber(_ date: Date) -> Int {
        Int(date.timeIntervalSince1970 / 86400)
    }

    private static func condition(city: City, day: Int, hour: Int = 12) -> (String, String) {
        var index = noise(city.seed, day * 31 + hour / 6) % conditions.count
        if city.baseTemp > 45 && index == 5 { index = 1 }
        if city.baseTemp < 35 && index == 3 { index = 5 }
        return conditions[index]
    }

    static func current(for city: City, at date: Date = Date()) -> Reading {
        let day = dayNumber(date)
        let hour = Calendar.current.component(.hour, from: date)
        return hourly(for: city, day: day, hour: hour)
    }

    static func hourly(for city: City, day: Int, hour: Int) -> Reading {
        let swing = Int(8 * sin(Double(hour - 9) / 24 * 2 * .pi))
        let dayShift = noise(city.seed, day) % 11 - 5
        let temp = city.baseTemp + swing + dayShift
        let c = condition(city: city, day: day, hour: hour)
        return Reading(temp: temp, high: city.baseTemp + dayShift + 8, low: city.baseTemp + dayShift - 8, condition: c.0, symbol: c.1)
    }

    static func daily(for city: City, from date: Date = Date()) -> [(Date, Reading)] {
        let start = dayNumber(date)
        return (0..<7).map { offset in
            let d = date.addingTimeInterval(Double(offset) * 86400)
            return (d, hourly(for: city, day: start + offset, hour: 14))
        }
    }
}

@available(iOS 26.0, *)
struct WeatherApp: View {
    @AppStorage("app.weather.city") private var cityIndex = 0

    var body: some View {
        let city = WeatherData.cities[max(0, min(cityIndex, WeatherData.cities.count - 1))]
        let now = WeatherData.current(for: city)
        let hour = Calendar.current.component(.hour, from: Date())
        let day = Int(Date().timeIntervalSince1970 / 86400)

        ScrollView {
            VStack(spacing: 18) {
                Picker("City", selection: $cityIndex) {
                    ForEach(WeatherData.cities.indices, id: \.self) { i in
                        Text(WeatherData.cities[i].name).tag(i)
                    }
                }
                .pickerStyle(.menu)
                .tint(.white)

                VStack(spacing: 4) {
                    Text(city.name).font(.largeTitle)
                    Text("\(now.temp)°").font(.system(size: 90, weight: .thin, design: .rounded))
                    Text(now.condition).font(.title3)
                    Text("H:\(now.high)°  L:\(now.low)°").font(.headline)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Label("HOURLY FORECAST", systemImage: "clock").font(.caption.bold()).opacity(0.7)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 22) {
                            ForEach(0..<24, id: \.self) { i in
                                let h = (hour + i) % 24
                                let reading = WeatherData.hourly(for: city, day: day + (hour + i) / 24, hour: h)
                                VStack(spacing: 8) {
                                    Text(i == 0 ? "Now" : "\(h):00").font(.caption.bold())
                                    Image(systemName: reading.symbol)
                                        .symbolRenderingMode(.multicolor)
                                        .font(.title3)
                                        .frame(height: 26)
                                    Text("\(reading.temp)°").font(.headline)
                                }
                            }
                        }
                    }
                }
                .weatherPanel()

                VStack(alignment: .leading, spacing: 10) {
                    Label("7-DAY FORECAST", systemImage: "calendar").font(.caption.bold()).opacity(0.7)
                    ForEach(Array(WeatherData.daily(for: city).enumerated()), id: \.offset) { index, item in
                        HStack {
                            Text(index == 0 ? "Today" : item.0.formatted(.dateTime.weekday(.abbreviated)))
                                .frame(width: 64, alignment: .leading)
                            Image(systemName: item.1.symbol)
                                .symbolRenderingMode(.multicolor)
                                .frame(width: 30)
                            Spacer()
                            Text("\(item.1.low)°").opacity(0.7)
                            Capsule()
                                .fill(LinearGradient(colors: [.cyan, .yellow, .orange], startPoint: .leading, endPoint: .trailing))
                                .frame(width: 90, height: 5)
                            Text("\(item.1.high)°")
                        }
                        .font(.headline)
                        if index < 6 { Divider().overlay(Color.white.opacity(0.3)) }
                    }
                }
                .weatherPanel()

                Text("Demo data for Kestrel OS. These cities are made up.")
                    .font(.footnote)
                    .opacity(0.7)
            }
            .foregroundStyle(.white)
            .padding()
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(
            LinearGradient(colors: [Color(red: 0.20, green: 0.45, blue: 0.85), Color(red: 0.45, green: 0.70, blue: 0.95)],
                           startPoint: .top, endPoint: .bottom)
        )
    }
}

@available(iOS 26.0, *)
extension View {
    func weatherPanel() -> some View {
        self
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .kestrelGlass(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

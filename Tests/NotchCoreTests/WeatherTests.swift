import XCTest
@testable import NotchCore

final class WeatherTests: XCTestCase {
    private func sample() -> Data {
        var hourTimes: [String] = []
        var temps: [Double] = []
        for h in 0..<48 {
            hourTimes.append(String(format: "2026-12-%02dT%02d:00", 6 + h / 24, h % 24))
            temps.append(Double(h))
        }
        let times = hourTimes.map { "\"\($0)\"" }.joined(separator: ",")
        let values = temps.map { String($0) }.joined(separator: ",")
        let codes = temps.map { _ in "1" }.joined(separator: ",")
        let json = """
        {"current":{"time":"2026-12-06T12:45","temperature_2m":3.4,"apparent_temperature":1.0,"relative_humidity_2m":74,"weather_code":0,"wind_speed_10m":9.2,"is_day":1},
         "hourly":{"time":[\(times)],"temperature_2m":[\(values)],"weather_code":[\(codes)],"is_day":[\(codes)]},
         "daily":{"time":["2026-12-06","2026-12-07","2026-12-08","2026-12-09","2026-12-10","2026-12-11"],
                  "weather_code":[0,3,61,2,71,95],
                  "temperature_2m_max":[5,4,3,4,1,6],"temperature_2m_min":[0,1,2,0,-3,2]}}
        """
        return Data(json.utf8)
    }

    func testParsesForecast() throws {
        let forecast = try XCTUnwrap(WeatherParser.parse(sample()))
        XCTAssertEqual(forecast.now.temperature, 3.4, accuracy: 0.01)
        XCTAssertEqual(forecast.now.humidity, 74)
        XCTAssertEqual(forecast.now.clock, "12:45")
        XCTAssertEqual(forecast.hours.count, 7)
        XCTAssertEqual(forecast.hours.first?.hour, "12")
        XCTAssertEqual(forecast.hours.last?.hour, "18")
        XCTAssertEqual(forecast.days.count, 5)
        // 7 December 2026 is a Monday.
        XCTAssertEqual(forecast.days.first?.weekdayName, "Pondelok")
        XCTAssertEqual(forecast.days.last?.high, 6)
        XCTAssertEqual(forecast.days[3].low, -3)
    }

    func testRejectsGarbage() {
        XCTAssertNil(WeatherParser.parse(Data("nezmysel".utf8)))
        XCTAssertNil(WeatherParser.parse(Data("{}".utf8)))
    }

    func testWeatherCodes() {
        XCTAssertEqual(WeatherCode.text(0), "Jasno")
        XCTAssertEqual(WeatherCode.symbol(0, isDay: false), "moon.stars.fill")
        XCTAssertEqual(WeatherCode.symbol(95), "cloud.bolt.fill")
        XCTAssertFalse(WeatherCode.text(61).isEmpty)
    }

    func testGeocoding() {
        let json = #"{"results":[{"name":"Bratislava","latitude":48.14816,"longitude":17.10674,"country":"Slovensko","admin1":"Bratislavský kraj"},{"name":"Bratislava","latitude":1.5,"longitude":2.5}]}"#
        let places = GeoParser.parse(Data(json.utf8))
        XCTAssertEqual(places.count, 2)
        XCTAssertEqual(places[0].subtitle, "Bratislavský kraj, Slovensko")
        XCTAssertEqual(places[1].subtitle, "")
        XCTAssertTrue(GeoParser.parse(Data("{}".utf8)).isEmpty)
    }
}

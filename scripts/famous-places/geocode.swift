// 유명 식당 좌표 찾기(Apple 지도) — fill_coords.py 가 부른다.
//   swift geocode.swift <입력.json> <출력.json>
// 입력: [{"id","names":[…],"address","city"}]   출력: {"id": {"lat","lon","name","how","meters"}}
// 주소를 좌표로 바꾼 뒤 그 둘레에서 가게 이름을 찾아, 이름이 맞고 주소에서 400m 안인 곳만 받는다.
// 주소를 못 찾으면 "이름 + 도시" 로 찾아 이름이 꼭 맞는 곳 하나만 받는다. 애매하면 비운다.
import Foundation
import MapKit
import CoreLocation

struct In: Decodable { let id: String; let names: [String]; let address: String; let city: String }
func norm(_ s: String) -> String {
    let f = s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
    return String(f.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
}
func matches(_ poi: String, _ names: [String]) -> Bool {
    let p = norm(poi); guard p.count >= 2 else { return false }
    return names.map(norm).contains { n in n.count >= 2 && (p == n || (min(p.count, n.count) >= 3 && (p.contains(n) || n.contains(p)))) }
}
func search(_ q: String, around c: CLLocationCoordinate2D?, meters: Double) async -> [MKMapItem] {
    let r = MKLocalSearch.Request(); r.naturalLanguageQuery = q
    if let c, meters > 0 { r.region = MKCoordinateRegion(center: c, latitudinalMeters: meters, longitudinalMeters: meters) }
    return (try? await MKLocalSearch(request: r).start())?.mapItems ?? []
}
let args = CommandLine.arguments
let items = try JSONDecoder().decode([In].self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
var out: [String: [String: Any]] = [:]
func locate(_ address: String) async -> CLLocation? {
    if let r = MKGeocodingRequest(addressString: address), let l = (try? await r.mapItems)?.first?.location { return l }
    return await search(address, around: nil, meters: 0).first?.location
}
for it in items {
    try? await Task.sleep(nanoseconds: 1_300_000_000)
    let anchor = await locate(it.address)
    var hit: (MKMapItem, String, Double)?
    if let anchor {
        for name in it.names {
            let found = await search(name, around: anchor.coordinate, meters: 1500)
                .filter { matches($0.name ?? "", it.names) }
                .map { ($0, $0.location.distance(from: anchor) ?? 1e9) }
                .filter { $0.1 <= 400 }.min { $0.1 < $1.1 }
            if let found { hit = (found.0, "주소 둘레에서 이름 일치", found.1); break }
            try? await Task.sleep(nanoseconds: 600_000_000)
        }
    }
    if hit == nil {
        for name in it.names.prefix(2) {
            let found = await search("\(name) \(it.city)", around: anchor?.coordinate, meters: 30000)
                .filter { norm($0.name ?? "") == norm(name) }
            if found.count == 1, let f = found.first {
                let d = anchor.flatMap { f.location.distance(from: $0) } ?? -1
                if d < 0 || d <= 1500 { hit = (f, "이름 + 도시로 하나만 나옴", d); break }
            }
            try? await Task.sleep(nanoseconds: 600_000_000)
        }
    }
    if let (m, how, d) = hit {
        let c = m.location.coordinate
        out[it.id] = ["lat": c.latitude, "lon": c.longitude, "name": m.name ?? "", "how": how, "meters": Int(d)]
        FileHandle.standardError.write("✓ \(it.id) ← \(m.name ?? "") (\(Int(d))m)\n".data(using: .utf8)!)
    } else {
        FileHandle.standardError.write("– \(it.id) 못 찾음\(anchor == nil ? " (주소도 못 찾음)" : "")\n".data(using: .utf8)!)
    }
}
try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: args[2]))

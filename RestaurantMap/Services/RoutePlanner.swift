//
//  RoutePlanner.swift
//  인생 맛집
//
//  가볼 곳 여러 집을 가장 짧게 도는 순서. 지도 ▸ 더 보기 ▸ "가볼 곳 순서대로 돌기" 가 쓴다.
//  직선거리로 잰다 — 길 안내는 한 구간씩 지도 앱이 한다. 네트워크를 쓰지 않아 바로 나온다.
//  가까운 곳부터 고른 뒤(nearest neighbor) 엇갈린 구간을 뒤집어 푼다(2-opt). 몇십 곳까지는 충분히 짧다.
//

import CoreLocation

enum RoutePlanner {
    /// 한 번에 도는 최대 수 — 넘으면 출발점에서 가까운 것부터.
    static let maxStops = 20

    /// `stops` 를 도는 순서(색인). 돌아오지 않는 한 방향 길이다.
    /// `start` 가 있으면 거기서 출발하고, 없으면 가장 짧아지는 집에서 출발한다.
    static func order(from start: CLLocationCoordinate2D?, stops: [CLLocationCoordinate2D]) -> [Int] {
        guard stops.count > 1 else { return Array(stops.indices) }
        let starts: [Int?] = start == nil ? stops.indices.map { $0 } : [nil]
        let best = starts
            .map { first in improved(nearestNeighbor(from: start, firstStop: first, stops: stops), from: start, stops: stops) }
            .min { length(of: $0, from: start, stops: stops) < length(of: $1, from: start, stops: stops) }
        return best ?? Array(stops.indices)
    }

    /// 출발점부터 순서대로 돈 거리(미터).
    static func length(of order: [Int], from start: CLLocationCoordinate2D?, stops: [CLLocationCoordinate2D]) -> Double {
        let path = (start.map { [$0] } ?? []) + order.map { stops[$0] }
        return zip(path, path.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }

    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    // MARK: - 내부

    /// 지금 자리에서 가장 가까운 집으로 차례로 간다.
    private static func nearestNeighbor(from start: CLLocationCoordinate2D?, firstStop: Int?,
                                        stops: [CLLocationCoordinate2D]) -> [Int] {
        var left = Set(stops.indices)
        var order: [Int] = []
        var here = start
        if let firstStop {
            order.append(firstStop)
            left.remove(firstStop)
            here = stops[firstStop]
        }
        while let next = left.min(by: { distance(here!, stops[$0]) < distance(here!, stops[$1]) }) {
            order.append(next)
            left.remove(next)
            here = stops[next]
        }
        return order
    }

    /// 두 구간이 엇갈리면 그 사이를 뒤집는다. 더 줄어들지 않을 때까지.
    /// 출발점(내 위치, 없으면 첫 집)은 움직이지 않는다.
    private static func improved(_ order: [Int], from start: CLLocationCoordinate2D?,
                                 stops: [CLLocationCoordinate2D]) -> [Int] {
        // path[0] 은 출발점 — 고정. 끝은 열려 있다(돌아오지 않는다).
        var path = (start.map { [$0] } ?? []) + order.map { stops[$0] }
        var order = order
        let offset = start == nil ? 0 : 1
        let n = path.count
        var better = true
        while better {
            better = false
            for i in 0..<(n - 2) {
                for j in (i + 2)..<n {
                    // i→i+1 과 j→j+1 을 i→j 와 i+1→j+1 로 바꿔 본다 (j 가 끝이면 뒤 구간은 없다)
                    let before = distance(path[i], path[i + 1]) + (j + 1 < n ? distance(path[j], path[j + 1]) : 0)
                    let after = distance(path[i], path[j]) + (j + 1 < n ? distance(path[i + 1], path[j + 1]) : 0)
                    if after + 0.01 < before {
                        path[(i + 1)...j].reverse()
                        order[(i + 1 - offset)...(j - offset)].reverse()
                        better = true
                    }
                }
            }
        }
        return order
    }
}

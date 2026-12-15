import UIKit

/// 图片加载：域名故障转移 + AES-CBC 解密 + 内存/磁盘缓存。
final class ONEImageLoader {
    static let shared = ONEImageLoader()

    private let cache = NSCache<NSString, UIImage>()
    private var badHosts = Set<String>()
    private let queue = DispatchQueue(label: "one.image", qos: .utility, attributes: .concurrent)
    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.httpAdditionalHeaders = ["User-Agent": ONEConst.ua]
        session = URLSession(configuration: cfg)
    }

    func cached(_ url: String) -> UIImage? { cache.object(forKey: url as NSString) }

    private func join(_ base: String, _ path: String) -> String {
        var b = base
        if b.hasSuffix("/") { b.removeLast() }
        var p = path
        if !p.hasPrefix("http") && !p.hasPrefix("/") { p = "/" + p }
        return p.hasPrefix("http") ? p : b + p
    }

    /// 拉取并解密。回调在主线程。
    func load(_ path: String, completion: @escaping (UIImage?) -> Void) {
        guard !path.isEmpty else { completion(nil); return }
        if let hit = cache.object(forKey: path as NSString) {
            completion(hit); return
        }
        queue.async {
            let pool = ONEApi.shared.imagePool
            var tried = 0
            for base in pool {
                if self.badHosts.contains(base) { continue }
                tried += 1
                if tried > 3 { break }
                let url = self.join(base, path)
                guard let data = self.fetch(url) else { continue }
                // 明文图片
                if let img = UIImage(data: data) {
                    self.cache.setObject(img, forKey: path as NSString)
                    DispatchQueue.main.async { completion(img) }
                    return
                }
                // 密文：AES-128-CBC
                if data.count % 16 == 0,
                   let plain = aesCBC(data, key: Data(ONEConst.imgKey.utf8),
                                      iv: Data(ONEConst.imgIV.utf8), encrypt: false),
                   let img = UIImage(data: plain) {
                    self.cache.setObject(img, forKey: path as NSString)
                    DispatchQueue.main.async { completion(img) }
                    return
                }
            }
            DispatchQueue.main.async { completion(nil) }
        }
    }

    private func fetch(_ url: String) -> Data? {
        guard let u = URL(string: url) else { return nil }
        var req = URLRequest(url: u)
        req.httpMethod = "GET"
        let sem = DispatchSemaphore(value: 0)
        var out: Data?
        let task = session.dataTask(with: req) { data, resp, _ in
            defer { sem.signal() }
            guard let data = data else { return }
            // 劫持检测：返回 HTML 就废弃该域名
            if let head = String(data: data.prefix(64), encoding: .utf8),
               head.lowercased().contains("<html") {
                if let host = u.host { self.badHosts.insert("https://\(host)") }
                return
            }
            out = data
        }
        task.resume()
        _ = sem.wait(timeout: .now() + 20)
        return out
    }
}

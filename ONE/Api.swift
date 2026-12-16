import Foundation
import CommonCrypto

// MARK: - 基础工具

func md5hex(_ s: String) -> String {
    let d = Data(s.utf8)
    var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
    d.withUnsafeBytes { buff in
        _ = CC_MD5(buff.baseAddress, CC_LONG(d.count), &digest)
    }
    return digest.map { String(format: "%02x", $0) }.joined()
}

/// AES-128-CBC 加解密。
func aesCBC(_ data: Data, key: Data, iv: Data, encrypt: Bool) -> Data? {
    let outCap = data.count + kCCBlockSizeAES128
    var out = Data(count: outCap)
    var moved = 0
    let ok = out.withUnsafeMutableBytes { outBuff in
        data.withUnsafeBytes { inBuff in
            key.withUnsafeBytes { keyBuff in
                iv.withUnsafeBytes { ivBuff in
                    CCCrypt(encrypt ? CCOperation(kCCEncrypt) : CCOperation(kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBuff.baseAddress, key.count,
                            ivBuff.baseAddress,
                            inBuff.baseAddress, data.count,
                            outBuff.baseAddress, outCap,
                            &moved)
                }
            }
        }
    }
    guard ok == kCCSuccess else { return nil }
    return Data(out.prefix(moved))
}

/// AES-ECB、无填充（HLS 分片与图片用）。
func aesECB(_ data: Data, key: Data, encrypt: Bool) -> Data? {
    let outCap = data.count + kCCBlockSizeAES128
    var out = Data(count: outCap)
    var moved = 0
    let ok = out.withUnsafeMutableBytes { outBuff in
        data.withUnsafeBytes { inBuff in
            key.withUnsafeBytes { keyBuff in
                CCCrypt(encrypt ? CCOperation(kCCEncrypt) : CCOperation(kCCDecrypt),
                        CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(0),
                        keyBuff.baseAddress, key.count,
                        nil,
                        inBuff.baseAddress, data.count,
                        outBuff.baseAddress, outCap,
                        &moved)
            }
        }
    }
    guard ok == kCCSuccess else { return nil }
    return Data(out.prefix(moved))
}

func pctEnc(_ s: String) -> String {
    s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s
}

let ONE_YMD: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    return f
}()

func dateBack(_ days: Int) -> String {
    let d = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
    return ONE_YMD.string(from: d)
}

func fmtTime(_ ms: Int) -> String {
    let s = ms / 1000
    let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec)
                 : String(format: "%02d:%02d", m, sec)
}

// MARK: - 协议常量

struct ONEConst {
    static let signKey = "m4n2hjPeYWkD6tFpqKF^3HO^h24P@idT"
    static let cbcKey = "l*bv%Ziq000Biaog"
    static let cbcIV = "8597506002939249"
    static let imgKey = "saIZXc4yMvq0Iz56"
    static let imgIV = "kbJYtBJUECT0oyjo"
    static let appVersion = "1.6.0"
    static let hosts = [
        "https://api.j7y675.com", "https://api.632d809.com", "https://api.3459381.com",
        "https://api.61c76a0.com", "https://api.em1oifd0.com", "https://api.5ce3771.com",
        "https://api.43b8477.com", "https://api.35a46dd.com", "https://api.2b37894.com"
    ]
    static let ua = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) "
        + "AppleWebKit/605.1.15 Version/18.0 Mobile/15E148 Safari/604.1"

    /// 模型：1 图文 2 问答 3 视频 4 图集 5 电台 6 点播
    static let models: [(Int, String)] = [(1, "图文"), (2, "问答"), (3, "视频"),
                                          (4, "图集"), (5, "电台"), (6, "点播")]
    /// 点播标签（顺序与官方一致）
    static let tags: [(Int, String)] = [(1, "欧美"), (2, "日本"), (7, "LTX破解"),
                                        (3, "国产"), (6, "AI短剧"), (4, "直播")]
    /// 演员国籍
    static let navs: [(Int, String)] = [(1, "日本"), (2, "中国"), (3, "美国"), (4, "俄罗斯")]
}

// MARK: - 条目模型

struct ONEItem {
    let id: String
    let title: String
    let thumb: String
    let modelId: Int
    let date: String
    let like: Int
    let author: String
    let raw: [String: Any]

    init?(_ o: [String: Any]) {
        let rawId = o["id"]
        guard !(rawId is NSNull), let rawId = rawId else { return nil }
        let sid = "\(rawId)"
        guard sid.count > 0 else { return nil }
        self.id = sid
        var t = o["title"] as? String ?? ""
        if t.isEmpty { t = o["main_name"] as? String ?? "" }
        if t.isEmpty { t = o["name"] as? String ?? "" }
        self.title = t
        var th = o["thumb"] as? String ?? ""
        if th.isEmpty { th = o["thumbnail"] as? String ?? "" }
        self.thumb = th
        self.modelId = o["model_id"] as? Int ?? 0
        self.date = o["published_at"] as? String ?? ""
        self.like = o["like_number"] as? Int ?? 0
        self.author = o["author"] as? String ?? ""
        self.raw = o
    }

    var meta: String {
        var parts: [String] = []
        if author.count > 0 {
            parts.append(author.hasPrefix("by") ? author : "by " + author)
        }
        if date.count >= 10 { parts.append(String(date.prefix(10))) }
        if like > 0 {
            parts.append("♥ " + (like >= 1000 ? "\(like / 1000)k" : "\(like)"))
        }
        return parts.joined(separator: "  ")
    }

    /// 简介（description 优先，没有则 subtitle），压缩空白。
    var desc: String {
        var s = raw["description"] as? String ?? ""
        if s.isEmpty { s = raw["subtitle"] as? String ?? "" }
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - 协议客户端

final class ONEApi {
    static let shared = ONEApi()

    private(set) var host: String = ""
    private(set) var uuid: String = UUID().uuidString.lowercased()
    private(set) var token: String = ""
    private(set) var userKey: String = ""
    private var lastTs: Int64 = 0
    private var booted = false
    private(set) var lastError: String = ""
    private var rawPools: [String: [String]] = [:]
    private var imgHosts: [String] = []
    private var videoHosts: [String] = []
    private var hlsHosts: [String] = []
    private var audioHosts: [String] = []
    private let lock = NSRecursiveLock()
    private let session: URLSession

    var isBooted: Bool {
        lock.lock(); defer { lock.unlock() }
        return booted && !token.isEmpty
    }
    var imagePool: [String] { lock.lock(); defer { lock.unlock() }; return imgHosts }
    var videoPool: [String] { lock.lock(); defer { lock.unlock() }; return videoHosts }
    var hlsPool: [String] { lock.lock(); defer { lock.unlock() }; return hlsHosts }
    var audioPool: [String] { lock.lock(); defer { lock.unlock() }; return audioHosts }

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 40
        cfg.httpAdditionalHeaders = ["User-Agent": ONEConst.ua]
        session = URLSession(configuration: cfg)
    }

    // MARK: 签名

    private func nextTs() -> String {
        lock.lock()
        defer { lock.unlock() }
        var t = Int64(Date().timeIntervalSince1970)
        if t <= lastTs { t = lastTs + 1 }
        lastTs = t
        return String(t)
    }

    private func sign(_ ts: String) -> String {
        return md5hex(md5hex("0.0.0.0.3.\(ts).\(userKey).\(uuid)") + ONEConst.signKey)
    }

    private func encForm(_ form: String) -> String {
        let key = Data(ONEConst.cbcKey.utf8)
        let iv = Data(ONEConst.cbcIV.utf8)
        guard let enc = aesCBC(Data(form.utf8), key: key, iv: iv, encrypt: true) else { return "" }
        return enc.base64EncodedString()
    }

    private func decBody(_ text: String) -> [String: Any] {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return [:] }
        if s.hasPrefix("{"), let obj = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any] {
            return obj
        }
        guard let raw = Data(base64Encoded: s) else { return [:] }
        let key = Data(ONEConst.cbcKey.utf8)
        let iv = Data(ONEConst.cbcIV.utf8)
        guard let dec = aesCBC(raw, key: key, iv: iv, encrypt: false),
              let obj = try? JSONSerialization.jsonObject(with: dec) as? [String: Any] else {
            return [:]
        }
        return obj
    }

    // MARK: 请求

    func call(_ path: String, _ form: String = "", accept: String = "*/*") -> [String: Any] {
        var order: [String] = []
        if !host.isEmpty { order.append(host) }
        for h in ONEConst.hosts where h != host { order.append(h) }

        var last = ""
        for h in order {
            var req = URLRequest(url: URL(string: h + path)!)
            req.httpMethod = "POST"
            let ts = nextTs()
            req.setValue("3", forHTTPHeaderField: "platform")
            req.setValue(uuid, forHTTPHeaderField: "uuid")
            req.setValue(ts, forHTTPHeaderField: "timestamp")
            req.setValue(token, forHTTPHeaderField: "token")
            req.setValue(ONEConst.appVersion, forHTTPHeaderField: "app-version")
            req.setValue(sign(ts), forHTTPHeaderField: "sign")
            req.setValue(userKey, forHTTPHeaderField: "user-key")
            req.setValue("0.0.0.0", forHTTPHeaderField: "ip")
            req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            req.setValue(accept, forHTTPHeaderField: "Accept")
            req.setValue("https://j7tu.com", forHTTPHeaderField: "Origin")
            req.setValue("https://j7tu.com/", forHTTPHeaderField: "Referer")
            req.httpBody = Data(encForm(form).utf8)

            let sem = DispatchSemaphore(value: 0)
            var resp: [String: Any] = [:]
            var ok = false
            var fail = ""
            let task = session.dataTask(with: req) { data, response, error in
                defer { sem.signal() }
                if let error = error {
                    fail = error.localizedDescription
                    return
                }
                if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                    fail = "HTTP \(http.statusCode)"
                    return
                }
                guard let data = data, let txt = String(data: data, encoding: .utf8) else {
                    fail = "空响应"
                    return
                }
                let js = self.decBody(txt)
                let code = js["code"] as? Int ?? -1
                if code == 200 || code == 0 {
                    self.host = h
                    resp = js
                    ok = true
                } else {
                    let msg = js["message"] as? String ?? ""
                    fail = "code=\(code) \(msg)"
                }
            }
            task.resume()
            if sem.wait(timeout: .now() + 12) == .timedOut {
                task.cancel()
                last = "\(h) 超时"
                continue
            }
            if ok {
                lastError = ""
                return resp
            }
            last = "\(h) " + (fail.isEmpty ? "无返回" : fail)
        }
        lastError = last.isEmpty ? "网络请求失败" : last
        return ["code": -1, "message": lastError]
    }

    // MARK: 启动

    func bootstrap(force: Bool = false) {
        lock.lock()
        defer { lock.unlock() }
        if booted && !force { return }

        token = ""
        userKey = ""
        var data: [String: Any] = [:]
        for _ in 0..<2 {
            let js = call("/v2.5/bootstrap")
            if let d = js["data"] as? [String: Any], !d.isEmpty {
                data = d
                break
            }
        }
        if data.isEmpty {
            lastError = "初始化失败：" + (lastError.isEmpty ? "服务器无响应" : lastError)
            return
        }
        if let user = data["user"] as? [String: Any] {
            if let t = user["token"] as? String, !t.isEmpty { token = t }
            if let uk = user["user_key"] as? String { userKey = uk }
        }
        if token.isEmpty {
            lastError = "初始化失败：服务器未返回 token"
            return
        }
        if let dom = data["domain"] as? [String: Any] {
            rawPools.removeAll()
            for (k, v) in dom {
                if let arr = v as? [Any] {
                    let lst = arr.compactMap { $0 as? String }.filter { !$0.isEmpty }
                    if !lst.isEmpty { rawPools[k] = lst }
                }
            }
            imgHosts = []
            for k in ["flutter_img", "resource", "image", "image_low"] {
                addHosts(&imgHosts, rawPools[k] ?? [])
            }
            videoHosts = []
            for k in ["video", "vdl", "vplay"] {
                addHosts(&videoHosts, rawPools[k] ?? [])
            }
            hlsHosts = rawPools["video_hls"] ?? []
            audioHosts = []
            for k in ["audio", "audl"] {
                addHosts(&audioHosts, rawPools[k] ?? [])
            }
        }
        booted = true
        lastError = ""
    }

    private func addHosts(_ out: inout [String], _ add: [String]) {
        for s in add where !out.contains(s) { out.append(s) }
    }

    // MARK: 列表

    private func toItems(_ js: [String: Any]) -> [ONEItem] {
        if let arr = js["data"] as? [Any] {
            return arr.compactMap { dict in
                guard let d = dict as? [String: Any] else { return nil }
                return ONEItem(d)
            }
        }
        if let d = js["data"] as? [String: Any] {
            for k in ["list", "info", "items"] {
                if let arr = d[k] as? [Any] {
                    return arr.compactMap { dict in
                        guard let o = dict as? [String: Any] else { return nil }
                        return ONEItem(o)
                    }
                }
            }
        }
        if let arr = js["list"] as? [Any] {
            return arr.compactMap { dict in
                guard let o = dict as? [String: Any] else { return nil }
                return ONEItem(o)
            }
        }
        return []
    }

    func day(_ date: String) -> [ONEItem] {
        return toItems(call("/v2.5/article/day", "published_at=\(date)"))
    }

    func discovery(model: Int, tag: Int, date: String, sort: String) -> [ONEItem] {
        var form = "model_id=\(model)"
        if tag > 0 { form += "&demand_tag_id=\(tag)" }
        form += "&published_at=\(date)&page=1&size=10&sort=\(sort)"
        return toItems(call("/v2.5/article/discovery", form))
    }

    func detail(_ id: String) -> [String: Any] {
        return call("/v2.5/article/detail", "id=\(pctEnc(id))",
                    accept: "application/vnd.apple.mpegurl")["data"] as? [String: Any] ?? [:]
    }

    // MARK: 完整直链扫描

    private func postTo(_ h: String, _ path: String, _ form: String, _ accept: String) -> [String: Any] {
        var req = URLRequest(url: URL(string: h + path)!)
        req.httpMethod = "POST"
        let ts = nextTs()
        req.setValue("3", forHTTPHeaderField: "platform")
        req.setValue(uuid, forHTTPHeaderField: "uuid")
        req.setValue(ts, forHTTPHeaderField: "timestamp")
        req.setValue(token, forHTTPHeaderField: "token")
        req.setValue(ONEConst.appVersion, forHTTPHeaderField: "app-version")
        req.setValue(sign(ts), forHTTPHeaderField: "sign")
        req.setValue(userKey, forHTTPHeaderField: "user-key")
        req.setValue("0.0.0.0", forHTTPHeaderField: "ip")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue(accept, forHTTPHeaderField: "Accept")
        req.setValue("https://j7tu.com", forHTTPHeaderField: "Origin")
        req.setValue("https://j7tu.com/", forHTTPHeaderField: "Referer")
        req.httpBody = Data(encForm(form).utf8)

        let sem = DispatchSemaphore(value: 0)
        var resp: [String: Any] = [:]
        let task = session.dataTask(with: req) { data, response, error in
            defer { sem.signal() }
            guard error == nil else { return }
            if let http = response as? HTTPURLResponse, http.statusCode != 200 { return }
            guard let data = data, let txt = String(data: data, encoding: .utf8) else { return }
            let js = self.decBody(txt)
            let code = js["code"] as? Int ?? -1
            if code == 200 || code == 0 { resp = js }
        }
        task.resume()
        if sem.wait(timeout: .now() + 12) == .timedOut { task.cancel() }
        return resp
    }

    private var fullCache: [String: (TimeInterval, [String: Any], Bool)] = [:]

    private func storeFull(_ id: String, _ data: [String: Any], _ has: Bool) {
        lock.lock()
        fullCache[id] = (Date().timeIntervalSince1970, data, has)
        if fullCache.count > 200 {
            for k in Array(fullCache.keys.prefix(50)) { fullCache.removeValue(forKey: k) }
        }
        lock.unlock()
    }

    /// 取详情并尽量拿到完整直链 video_download。
    /// 第一次就带 type=video；没有完整直链时 9 个节点并发扫、最多 4 轮。
    /// 缓存：命中完整版 10 分钟，未命中 1 分钟。
    func detailVideo(_ id: String) -> [String: Any] {
        let now = Date().timeIntervalSince1970
        lock.lock()
        if let c = fullCache[id], now - c.0 < (c.2 ? 600 : 60) {
            let d = c.1
            lock.unlock()
            return d
        }
        lock.unlock()

        let form = "id=\(pctEnc(id))&type=video"
        let accept = "application/vnd.apple.mpegurl"
        var best: [String: Any] = [:]
        let host0 = host.isEmpty ? ONEConst.hosts[0] : host
        let first = postTo(host0, "/v2.5/article/detail", form, accept)
        if let d = first["data"] as? [String: Any], !d.isEmpty {
            best = d
            if !(d["video_download"] as? String ?? "").isEmpty {
                storeFull(id, d, true)
                return d
            }
        }

        for _ in 0..<4 {
            var found: [String: Any]?
            var firstData: [String: Any]?
            let resLock = NSLock()
            let group = DispatchGroup()
            for h in ONEConst.hosts {
                group.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    let js = self.postTo(h, "/v2.5/article/detail", form, accept)
                    let d = js["data"] as? [String: Any] ?? [:]
                    resLock.lock()
                    if !d.isEmpty {
                        if firstData == nil { firstData = d }
                        if found == nil && !(d["video_download"] as? String ?? "").isEmpty {
                            found = d
                        }
                    }
                    resLock.unlock()
                    group.leave()
                }
            }
            group.wait()
            if let f = found {
                storeFull(id, f, true)
                return f
            }
            if best.isEmpty, let fd = firstData { best = fd }
        }
        if !best.isEmpty { storeFull(id, best, false) }
        return best
    }

    func search(_ kw: String, page: Int) -> [ONEItem] {
        return toItems(call("/v2.5/article/search",
                            "keyword=\(pctEnc(kw))&page=\(page)"))
    }

    func audioList() -> [ONEItem] {
        return toItems(call("/v2.5/audio/list", "page=1"))
    }

    func navActors(_ nav: Int, page: Int, size: Int = 20) -> [ONEItem] {
        return toItems(call("/v2.5/actor/getMainNavigationActors",
                            "main_navigation_id=\(nav)&page=\(page)&size=\(size)"))
    }

    func actorDetail(_ id: String) -> [String: Any] {
        return call("/v2.5/actor/detail", "id=\(pctEnc(id))")["data"] as? [String: Any] ?? [:]
    }

    func actorArticles(_ id: String, page: Int, size: Int = 20, sort: String = "published_at") -> [ONEItem] {
        let s = sort == "like_number" ? "like_number" : "published_at"
        return toItems(call("/v2.5/actor/getActorArticles",
                            "id=\(pctEnc(id))&page=\(page)&size=\(size)&sort=\(s)"))
    }

    // MARK: 分页（与安卓端一致：每页 20 个日期点，块内凑满 20 条）

    let pageSize = 20
    let ptsPerPage = 20
    let pointStep = 5
    let batch = 3
    let lookahead = 2

    func pageItems(cat: ONECat, page: Int) -> [ONEItem] {
        if !booted || token.isEmpty {
            if lastError.isEmpty { lastError = "初始化尚未完成" }
            return []
        }
        var out: [ONEItem] = []
        var seen = Set<String>()

        switch cat.kind {
        case .day:
            // 每页 4 天，步长 1
            var idx = 0
            let start = (page - 1) * 4
            while idx < 4 && out.count < pageSize {
                let items = day(dateBack(start + idx))
                for it in items where seen.insert(it.id).inserted { out.append(it) }
                idx += 1
            }
            return Array(out.prefix(pageSize))

        case .actors(let nav):
            return navActors(nav, page: page)

        case .actorWorks(let aid):
            return actorArticles(aid, page: page)

        case .audio:
            let all = audioList()
            let start = (page - 1) * 60
            if start >= all.count { return [] }
            return Array(all[start..<min(all.count, start + 60)])

        case .discovery(let model, let tag, let sort):
            for r in 0...lookahead {
                let base = (page - 1 + r) * ptsPerPage
                var used = 0
                var got = 0
                while used < ptsPerPage && out.count < pageSize {
                    let n = min(batch, ptsPerPage - used)
                    for i in 0..<n {
                        let d = dateBack((base + used + i) * pointStep)
                        for it in discovery(model: model, tag: tag, date: d, sort: sort)
                        where seen.insert(it.id).inserted {
                            out.append(it)
                            got += 1
                        }
                    }
                    used += n
                }
                if got > 0 { break }
            }
            return Array(out.prefix(pageSize))
        }
    }
}

// MARK: - 会话持久化

struct ONESession {
    static let tokenKey = "one_token"
    static let userKey = "one_user_key"
    static let nickKey = "one_nick"

    static func load() -> (token: String, userKey: String, nick: String) {
        let d = UserDefaults.standard
        return (d.string(forKey: tokenKey) ?? "", d.string(forKey: userKey) ?? "",
                d.string(forKey: nickKey) ?? "")
    }

    static func save(token: String, userKey: String, nick: String) {
        let d = UserDefaults.standard
        d.set(token, forKey: tokenKey)
        d.set(userKey, forKey: userKey)
        d.set(nick, forKey: nickKey)
    }
}

// MARK: - 分类模型

enum ONEClassKind {
    case day
    case discovery(model: Int, tag: Int, sort: String)
    case actors(nav: Int)
    case actorWorks(String)
    case audio
}

struct ONECat {
    let id: String
    let name: String
    let kind: ONEClassKind

    init(_ id: String, _ name: String, _ kind: ONEClassKind) {
        self.id = id
        self.name = name
        self.kind = kind
    }

    static var all: [ONECat] {
        var list: [ONECat] = []
        list.append(ONECat("day", "首页", .day))
        list.append(ONECat("vod", "点播", .discovery(model: 6, tag: 0, sort: "published_at")))
        for (t, n) in ONEConst.tags {
            list.append(ONECat("vod_tag\(t)", "点播·\(n)",
                               .discovery(model: 6, tag: t, sort: "published_at")))
        }
        for (m, n) in ONEConst.models where m != 6 {
            list.append(ONECat("m\(m)", n, .discovery(model: m, tag: 0, sort: "published_at")))
        }
        for (nav, n) in ONEConst.navs {
            list.append(ONECat("nav\(nav)", "演员·\(n)", .actors(nav: nav)))
        }
        list.append(ONECat("audio", "音频库", .audio))
        return list
    }
}

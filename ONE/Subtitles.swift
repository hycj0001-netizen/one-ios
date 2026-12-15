import Foundation

/// 字幕：SRT / WebVTT / ASS 解析 + 迅雷字幕搜索 + subtitlecat 备用。
final class ONESubtitles {

    struct Cue {
        let start: Int   // 毫秒
        let end: Int
        let text: String
    }

    struct Hit {
        let name: String
        let url: String
        let format: String
        let language: String
    }

    var cues: [Cue] = []
    var format = ""
    var source = ""

    var isEmpty: Bool { cues.isEmpty }

    // MARK: 解析

    private static let srtTime = try! NSRegularExpression(
        pattern: "(\\d{1,2}):(\\d{2}):(\\d{2})[,.](\\d{1,3})\\s*-->\\s*(\\d{1,2}):(\\d{2}):(\\d{2})[,.](\\d{1,3})")

    static func parse(_ content: String, name: String = "") -> ONESubtitles? {
        let t = ONESubtitles()
        t.source = name
        let head = String(content.prefix(4096)).lowercased()
        if head.contains("[script info]") || head.contains("dialogue:") {
            t.format = "ASS"
            t.parseAss(content)
        } else if head.hasPrefix("webvtt") || head.contains("webvtt") {
            t.format = "VTT"
            t.parseSrtLike(content)
        } else {
            t.format = "SRT"
            t.parseSrtLike(content)
        }
        t.cues.sort { $0.start < $1.start }
        return t
    }

    private func ms(_ h: Int, _ m: Int, _ s: Int, _ frac: String) -> Int {
        var f = 0
        if !frac.isEmpty {
            let x = (frac + "000")
            f = Int(x.prefix(3)) ?? 0
        }
        return ((h * 3600 + m * 60 + s) * 1000) + f
    }

    private func stripTags(_ s: String) -> String {
        return s.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func parseSrtLike(_ content: String) {
        let lines = content.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
        var i = 0
        while i < lines.count {
            let line = lines[i].trimmingCharacters(in: .whitespaces)
            let ns = line as NSString
            let m = ONESubtitles.srtTime.firstMatch(in: line,
                range: NSRange(location: 0, length: ns.length))
            if m == nil { i += 1; continue }
            guard let m = m else { break }
            var g: [Int] = []
            for k in 1...8 {
                let r = m.range(at: k)
                if let rr = Range(r, in: line) {
                    g.append(Int(line[rr]) ?? 0)
                } else {
                    g.append(0)
                }
            }
            let cue = Cue(start: ms(g[0], g[1], g[2], frac(line, m, 4)),
                          end: ms(g[4], g[5], g[6], frac(line, m, 8)),
                          text: "")
            i += 1
            var sb: [String] = []
            while i < lines.count {
                let s = lines[i]
                let nss = s as NSString
                if ONESubtitles.srtTime.firstMatch(in: s, range: NSRange(location: 0, length: nss.length)) != nil { break }
                if s.trimmingCharacters(in: .whitespaces).isEmpty {
                    if !sb.isEmpty { break }
                } else if !isVttMeta(s) {
                    sb.append(stripTags(s))
                }
                i += 1
            }
            let text = sb.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                cues.append(Cue(start: cue.start, end: cue.end, text: text))
            }
        }
    }

    private func frac(_ line: String, _ m: NSTextCheckingResult, _ grp: Int) -> String {
        let r = m.range(at: grp)
        guard let rr = Range(r, in: line) else { return "" }
        return String(line[rr])
    }

    private func isVttMeta(_ s: String) -> Bool {
        let x = s.trimmingCharacters(in: .whitespaces)
        return x.hasPrefix("NOTE") || x.hasPrefix("STYLE") || x.hasPrefix("REGION")
            || x == "WEBVTT" || x.hasPrefix("WEBVTT ")
    }

    private func parseAss(_ content: String) {
        let lines = content.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n")
        var inEvents = false
        var startField = -1, endField = -1, textField = -1, styleField = -1
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("[") && line.hasSuffix("]") {
                inEvents = line.lowercased() == "[events]"
                continue
            }
            if !inEvents { continue }
            if line.lowercased().hasPrefix("format:") {
                let parts = line.dropFirst(7).split(separator: ",").map {
                    $0.trimmingCharacters(in: .whitespaces).lowercased()
                }
                startField = -1; endField = -1; textField = -1; styleField = -1
                for (i, p) in parts.enumerated() {
                    if p == "start" { startField = i }
                    else if p == "end" { endField = i }
                    else if p == "text" { textField = i }
                    else if p == "style" { styleField = i }
                }
                continue
            }
            if !line.lowercased().hasPrefix("dialogue:") { continue }
            if startField < 0 || endField < 0 || textField < 0 { continue }
            let body = String(line.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            var parts: [String] = []
            var idx = body.startIndex
            for _ in 0..<textField {
                guard let comma = body[idx...].firstIndex(of: ",") else { break }
                parts.append(String(body[idx..<comma]))
                idx = body.index(after: comma)
            }
            parts.append(String(body[idx...]))
            let maxField = max(max(startField, endField), textField)
            if parts.count <= maxField { continue }
            let st = parseAssTime(parts[startField])
            let en = parseAssTime(parts[endField])
            var text = parts[textField]
            text = text.replacingOccurrences(of: "\\{[^}]*\\}", with: "", options: .regularExpression)
            text = text.replacingOccurrences(of: "\\N", with: "\n")
                .replacingOccurrences(of: "\\n", with: "\n")
                .replacingOccurrences(of: "\\h", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty && en > st {
                cues.append(Cue(start: st, end: en, text: text))
            }
        }
    }

    private func parseAssTime(_ s: String) -> Int {
        let parts = s.trimmingCharacters(in: .whitespaces).split(separator: ":").map(String.init)
        guard parts.count == 3 else { return 0 }
        let h = Int(parts[0]) ?? 0, m = Int(parts[1]) ?? 0
        let secParts = parts[2].split(separator: ".").map(String.init)
        let sec = Int(secParts.first ?? "0") ?? 0
        var f = 0
        if secParts.count > 1 {
            f = Int((secParts[1] + "00").prefix(2)) ?? 0
        }
        return ((h * 3600 + m * 60 + sec) * 1000) + f * 10
    }

    /// 某个时间点应显示的条目。
    func active(_ pos: Int, offset: Int = 0) -> [Cue] {
        if cues.isEmpty { return [] }
        let p = pos - offset
        var out: [Cue] = []
        for c in cues {
            if c.start > p + 1000 { break }
            if p <= c.end && p >= c.start { out.append(c) }
        }
        return out
    }

    // MARK: 读取

    static func decode(_ data: Data) -> String {
        if data.count > 3 {
            let b = [UInt8](data.prefix(4))
            if b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF {
                return String(data: data.dropFirst(3), encoding: .utf8) ?? ""
            }
            if b[0] == 0xFF && b[1] == 0xFE { return String(data: data, encoding: .utf16LittleEndian) ?? "" }
            if b[0] == 0xFE && b[1] == 0xFF { return String(data: data, encoding: .utf16BigEndian) ?? "" }
        }
        if let s = String(data: data, encoding: .utf8) { return s }
        // GBK 回退
        let cfEnc = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        return String(data: data, encoding: String.Encoding(rawValue: cfEnc)) ?? ""
    }

    static func fetchData(_ url: String, headers: [String: String] = [:]) -> Data? {
        guard let u = URL(string: url) else { return nil }
        var req = URLRequest(url: u)
        req.setValue(ONEConst.ua, forHTTPHeaderField: "User-Agent")
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        let sem = DispatchSemaphore(value: 0)
        var out: Data?
        let task = URLSession.shared.dataTask(with: req) { data, _, _ in
            out = data
            sem.signal()
        }
        task.resume()
        _ = sem.wait(timeout: .now() + 20)
        return out
    }

    static func fromURL(_ url: String, name: String = "") -> ONESubtitles? {
        guard let data = fetchData(url) else { return nil }
        return parse(decode(data), name: name)
    }

    // MARK: 迅雷字幕搜索

    static func search(_ query: String, limit: Int = 20) -> [Hit] {
        var out: [Hit] = []
        let q = pctEnc(query.trimmingCharacters(in: .whitespacesAndNewlines))
        if q.isEmpty { return out }
        let cnt = max(10, min(30, limit))
        let urls = [
            "https://api-shoulei-ssl.xunlei.com/oracle/subtitle?name=\(q)&is_file=1&cnt=\(cnt)",
            "https://api-shoulei-ssl.xunlei.com/oracle/subtitle?name=\(q)&cnt=\(cnt)"
        ]
        for u in urls {
            guard let data = fetchData(u, headers: ["Referer": "https://sl-m-ssl.xunlei.com/"]) else { continue }
            let txt = decode(data)
            guard let obj = try? JSONSerialization.jsonObject(with: Data(txt.utf8)) as? [String: Any] else { continue }
            var arr = obj["data"] as? [[String: Any]] ?? []
            if arr.isEmpty, let sub = obj["data"] as? [String: Any] {
                arr = sub["sub"] as? [[String: Any]] ?? []
            }
            for o in arr {
                let url = (o["url"] as? String) ?? (o["surl"] as? String) ?? ""
                if url.isEmpty { continue }
                let ext = (o["ext"] as? String) ?? "srt"
                var name = (o["simple_name"] as? String) ?? (o["name"] as? String) ?? ""
                if name.isEmpty { name = url.components(separatedBy: "/").last ?? "字幕" }
                var lang = ""
                if let ls = o["languages"] as? [String], !ls.isEmpty {
                    lang = ls.joined(separator: "/")
                } else {
                    lang = (o["language"] as? String) ?? ""
                }
                if !lang.isEmpty && !name.contains(lang) {
                    name = "\(lang) · \(name)"
                }
                out.append(Hit(name: name, url: url, format: ext, language: lang))
            }
            if !out.isEmpty { break }
        }
        if out.count > limit { out = Array(out.prefix(limit)) }
        return out
    }
}

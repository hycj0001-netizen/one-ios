import UIKit
import AVFoundation

// MARK: - 详情页图片（按原比例自适应高度）

final class GalleryImageView: UIImageView {
    private var ratioConstraint: NSLayoutConstraint?

    init(path: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        contentMode = .scaleAspectFit
        clipsToBounds = true
        layer.cornerRadius = 8
        backgroundColor = UIColor(red: 0.10, green: 0.12, blue: 0.15, alpha: 1)
        let c = heightAnchor.constraint(equalTo: widthAnchor, multiplier: 0.75)
        c.isActive = true
        ratioConstraint = c
        ONEImageLoader.shared.load(path) { [weak self] img in
            guard let self = self, let img = img, img.size.width > 0 else { return }
            self.image = img
            let r = max(0.3, min(2.5, img.size.height / img.size.width))
            let nc = self.heightAnchor.constraint(equalTo: self.widthAnchor, multiplier: r)
            self.ratioConstraint?.isActive = false
            nc.isActive = true
            self.ratioConstraint = nc
        }
    }

    required init?(coder: NSCoder) { fatalError() }
}

final class DetailController: UIViewController, ONEPlayerDelegate {
    private let item: ONEItem
    private let playerView = ONEPlayerView()
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let gallery = UIStackView()
    private let titleLabel = UILabel()
    private let favBtn = UIButton(type: .system)
    private let infoLabel = UILabel()
    private let statusLabel = UILabel()
    private var detail: [String: Any] = [:]

    init(item: ONEItem) {
        self.item = item
        super.init(nibName: nil, bundle: nil)
        self.title = "详情"
    }

    required init?(coder: NSCoder) { fatalError() }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        navigationItem.title = "详情"

        view.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 10
        stack.alignment = .fill
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 0, left: 12, bottom: 24, right: 12)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor)
        ])

        // 播放器（无视频源时折叠）
        playerView.delegate = self
        stack.addArrangedSubview(playerView)
        playerView.translatesAutoresizingMaskIntoConstraints = false
        let aspect = playerView.heightAnchor.constraint(equalTo: playerView.widthAnchor,
                                                        multiplier: 9.0 / 16.0)
        aspect.priority = UILayoutPriority(999)
        aspect.isActive = true

        // 标题 + 收藏
        let head = UIStackView()
        head.axis = .horizontal
        head.alignment = .center
        head.spacing = 8
        titleLabel.numberOfLines = 0
        titleLabel.textColor = .white
        titleLabel.font = .boldSystemFont(ofSize: 20)
        titleLabel.text = item.title
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        head.addArrangedSubview(titleLabel)
        favBtn.setTitle("♡ 收藏", for: .normal)
        favBtn.setTitleColor(UIColor(red: 0.78, green: 0.82, blue: 0.85, alpha: 1), for: .normal)
        favBtn.titleLabel?.font = .systemFont(ofSize: 15)
        favBtn.contentHorizontalAlignment = .center
        favBtn.addTarget(self, action: #selector(toggleFav), for: .touchUpInside)
        favBtn.setContentHuggingPriority(.required, for: .horizontal)
        favBtn.setContentCompressionResistancePriority(.required, for: .horizontal)
        head.addArrangedSubview(favBtn)
        stack.addArrangedSubview(head)

        // 状态
        statusLabel.textColor = UIColor(red: 0.60, green: 0.64, blue: 0.68, alpha: 1)
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.numberOfLines = 0
        statusLabel.text = "加载中…"
        stack.addArrangedSubview(statusLabel)

        // 作者 + 正文
        infoLabel.textColor = UIColor(red: 0.72, green: 0.76, blue: 0.81, alpha: 1)
        infoLabel.font = .systemFont(ofSize: 15)
        infoLabel.numberOfLines = 0
        stack.addArrangedSubview(infoLabel)

        // 图集（封面 + download_images + multiple_pic + 正文内图片）
        gallery.axis = .vertical
        gallery.spacing = 10
        gallery.alignment = .fill
        stack.addArrangedSubview(gallery)

        stack.setCustomSpacing(6, after: stack.arrangedSubviews[0])
        refreshFav()
        loadDetail()
    }

    private func refreshFav() {
        favBtn.setTitle(ONEStore.isFav(item.id) ? "♥ 已收藏" : "♡ 收藏", for: .normal)
    }

    @objc private func toggleFav() {
        ONEStore.toggle(item)
        refreshFav()
    }

    // MARK: 加载

    private func loadDetail() {
        statusLabel.text = "加载中…"
        DispatchQueue.global(qos: .userInitiated).async {
            ONEApi.shared.bootstrap()
            let d = ONEApi.shared.detailVideo(self.item.id)
            let err = ONEApi.shared.lastError
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if d.isEmpty {
                    self.statusLabel.text = "详情加载失败" + (err.isEmpty ? "" : "：" + err)
                    return
                }
                self.detail = d
                self.applyDetail()
            }
        }
    }

    private func str(_ k: String) -> String {
        if let v = detail[k] as? String { return v }
        return ""
    }

    private func applyDetail() {
        if let t = detail["title"] as? String, !t.isEmpty {
            titleLabel.text = t
        }
        refreshFav()

        // 正文：content → video_content → description
        var raw = str("content")
        if raw.isEmpty { raw = str("video_content") }
        if raw.isEmpty { raw = str("description") }
        let body = htmlToText(raw)
        let author = str("author")
        let text = (author.isEmpty ? "" : author + "\n\n") + body
        infoLabel.text = text
        infoLabel.isHidden = text.isEmpty

        // 图片池
        var paths: [String] = []
        func add(_ s: String) {
            let p = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if !p.isEmpty && !p.hasPrefix("data:") && !paths.contains(p) { paths.append(p) }
        }
        add(str("thumb"))
        if paths.isEmpty { add(item.thumb) }
        if let arr = detail["download_images"] as? [Any] {
            for a in arr { if let s = a as? String { add(s) } }
        }
        if let arr = detail["multiple_pic"] as? [Any] {
            for a in arr {
                if let s = a as? String {
                    add(s)
                } else if let d = a as? [String: Any] {
                    if let s = d["url"] as? String { add(s) }
                    else if let s = d["pic"] as? String { add(s) }
                }
            }
        }
        for s in imagesFromHTML(str("content")) { add(s) }
        for s in imagesFromHTML(str("video_content")) { add(s) }
        for s in imagesFromHTML(str("description")) { add(s) }

        for v in gallery.arrangedSubviews {
            gallery.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        for p in paths {
            gallery.addArrangedSubview(GalleryImageView(path: p))
        }

        // 播放源
        let vid = firstVideoURL()
        let mid = detail["model_id"] as? Int ?? item.modelId
        let modelName = ONEConst.models.first(where: { $0.0 == mid })?.1 ?? "内容"
        if vid.isEmpty {
            playerView.isHidden = true
            statusLabel.text = modelName + " · 该条目没有视频源，图片见下方"
        } else {
            playerView.isHidden = false
            if !str("video_download").isEmpty {
                var t = "完整版"
                let len = str("length"), size = str("size")
                if !len.isEmpty { t += " · " + len }
                if !size.isEmpty { t += " · " + size }
                statusLabel.text = t
            } else if !str("video_file").isEmpty {
                statusLabel.text = "直链播放源"
            } else {
                statusLabel.text = "试看片段（完整源本次未下发）"
            }
            playerView.load(url: vid, title: item.title)
        }
    }

    private func firstVideoURL() -> String {
        let s = str
        if !s("video_download").isEmpty { return build(s("video_download"), kind: "video") }
        let vf = s("video_file")
        if !vf.isEmpty && vf != s("video_download") { return build(vf, kind: "video") }
        // 明文试看 MP4；HLS 清单是整文件 AES-ECB 密文，AVPlayer 直接拉会解析失败
        if !s("preview_video").isEmpty { return build(s("preview_video"), kind: "video") }
        if !s("audio_hls").isEmpty { return build(s("audio_hls"), kind: "audio") }
        if !s("audio_file").isEmpty { return build(s("audio_file"), kind: "audio") }
        return ""
    }

    private func build(_ path: String, kind: String) -> String {
        if path.hasPrefix("http") { return path }
        let hosts: [String]
        switch kind {
        case "hls": hosts = ONEApi.shared.hlsPool
        case "audio": hosts = ONEApi.shared.audioPool
        default: hosts = ONEApi.shared.videoPool
        }
        guard let base = hosts.first else { return path }
        var b = base
        if b.hasSuffix("/") { b.removeLast() }
        var p = path
        if !p.hasPrefix("/") { p = "/" + p }
        return b + p
    }

    // MARK: HTML 处理

    private func htmlToText(_ html: String) -> String {
        var s = html
        s = s.replacingOccurrences(of: "(?i)<br\\s*/?>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?i)</p\\s*>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?i)</div\\s*>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?i)</figure\\s*>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities: [(String, String)] = [
            ("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
            ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&#160;", " ")
        ]
        for (k, v) in entities {
            s = s.replacingOccurrences(of: k, with: v)
        }
        s = s.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\n[ \\t]+", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func imagesFromHTML(_ html: String) -> [String] {
        guard !html.isEmpty,
              let re = try? NSRegularExpression(pattern: "<img[^>]+src=[\"']([^\"']+)[\"']",
                                                options: [.caseInsensitive]) else { return [] }
        let ns = html as NSString
        var out: [String] = []
        for m in re.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            if m.numberOfRanges > 1 {
                let s = ns.substring(with: m.range(at: 1))
                if !s.isEmpty && !out.contains(s) { out.append(s) }
            }
        }
        return out
    }

    // MARK: 播放器回调

    func playerRequestFullscreen(_ p: ONEPlayerView) {
        let fs = FullscreenController()
        fs.url = p.currentURL
        fs.startMs = p.currentMs()
        fs.subtitle = p.subtitleTrack
        fs.subtitleOffset = p.subtitleOffset
        fs.videoTitle = p.titleText
        p.pause()
        fs.modalPresentationStyle = .fullScreen
        present(fs, animated: true)
    }

    func playerRequestExitFullscreen(_ p: ONEPlayerView) {
        dismiss(animated: true)
    }

    func playerRequestSubtitle(_ p: ONEPlayerView) {
        SubtitleUI.present(self, player: p)
    }
}

// MARK: - 全屏播放器

final class FullscreenController: UIViewController, ONEPlayerDelegate {
    var url = ""
    var startMs = 0
    var subtitle: ONESubtitles?
    var subtitleOffset = 0
    var videoTitle = ""
    private let playerView = ONEPlayerView()

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .allButUpsideDown
    }

    override var prefersStatusBarHidden: Bool { return true }
    override var prefersHomeIndicatorAutoHidden: Bool { return true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { return .all }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        modalPresentationCapturesStatusBarAppearance = true
        playerView.delegate = self
        playerView.setFullscreenUI(true)
        view.addSubview(playerView)
        playerView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            playerView.topAnchor.constraint(equalTo: view.topAnchor),
            playerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            playerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            playerView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        playerView.load(url: url, title: videoTitle)
        playerView.seek(to: startMs)
        if let s = subtitle { playerView.setSubtitle(s) }
        playerView.setSubtitleOffset(subtitleOffset)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        requestOrientation(.landscapeRight)
    }

    private func requestOrientation(_ mask: UIInterfaceOrientationMask) {
        if #available(iOS 16.0, *) {
            setNeedsUpdateOfSupportedInterfaceOrientations()
            if let scene = view.window?.windowScene
                ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
            }
        } else if mask == .landscapeRight {
            UIDevice.current.setValue(UIInterfaceOrientation.landscapeRight.rawValue, forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        } else {
            UIDevice.current.setValue(UIInterfaceOrientation.portrait.rawValue, forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }

    private func exitFullscreen() {
        requestOrientation(.portrait)
        dismiss(animated: true)
    }

    func playerRequestFullscreen(_ p: ONEPlayerView) {
        exitFullscreen()
    }

    func playerRequestExitFullscreen(_ p: ONEPlayerView) {
        exitFullscreen()
    }

    func playerRequestSubtitle(_ p: ONEPlayerView) {
        SubtitleUI.present(self, player: p)
    }
}

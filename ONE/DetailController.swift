import UIKit
import AVFoundation

final class DetailController: UIViewController, ONEPlayerDelegate {
    private let item: ONEItem
    private let playerView = ONEPlayerView()
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let titleLabel = UILabel()
    private let favBtn = UIButton(type: .system)
    private let descLabel = UILabel()
    private let statusLabel = UILabel()
    private let cover = UIImageView()
    private var detail: [String: Any] = [:]
    private var loaded = false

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

        // 播放器
        playerView.delegate = self
        stack.addArrangedSubview(playerView)
        playerView.translatesAutoresizingMaskIntoConstraints = false
        playerView.heightAnchor.constraint(equalTo: playerView.widthAnchor, multiplier: 9.0 / 16.0).isActive = true

        // 标题 + 收藏
        let head = UIStackView()
        head.axis = .horizontal
        head.alignment = .center
        head.spacing = 8
        titleLabel.numberOfLines = 0
        titleLabel.textColor = .white
        titleLabel.font = .boldSystemFont(ofSize: 19)
        titleLabel.text = item.title
        head.addArrangedSubview(titleLabel)
        favBtn.setTitle("♡ 收藏", for: .normal)
        favBtn.setTitleColor(.white, for: .normal)
        favBtn.titleLabel?.font = .systemFont(ofSize: 15)
        favBtn.contentHorizontalAlignment = .center
        favBtn.addTarget(self, action: #selector(toggleFav), for: .touchUpInside)
        favBtn.setContentHuggingPriority(.required, for: .horizontal)
        head.addArrangedSubview(favBtn)
        stack.addArrangedSubview(head)

        // 状态
        statusLabel.textColor = UIColor(white: 0.55, alpha: 1)
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.numberOfLines = 0
        statusLabel.text = "加载中…"
        stack.addArrangedSubview(statusLabel)

        // 简介
        descLabel.textColor = UIColor(white: 0.8, alpha: 1)
        descLabel.font = .systemFont(ofSize: 15)
        descLabel.numberOfLines = 0
        stack.addArrangedSubview(descLabel)

        // 封面
        cover.contentMode = .scaleAspectFit
        cover.backgroundColor = .black
        stack.addArrangedSubview(cover)

        stack.setCustomSpacing(4, after: stack.arrangedSubviews[0])

        if !item.thumb.isEmpty {
            ONEImageLoader.shared.load(item.thumb) { [weak self] img in
                self?.cover.image = img
            }
        }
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

    private func loadDetail() {
        DispatchQueue.global(qos: .userInitiated).async {
            ONEApi.shared.bootstrap()
            let d = ONEApi.shared.detail(self.item.id)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.detail = d
                self.applyDetail()
            }
        }
    }

    private func applyDetail() {
        if let t = detail["title"] as? String, !t.isEmpty {
            titleLabel.text = t
            navigationItem.title = t
        }
        if let desc = detail["desc"] as? String, !desc.isEmpty {
            descLabel.text = desc
        }
        let vid = firstVideoURL()
        if vid.isEmpty {
            statusLabel.text = "该条目没有视频源"
            return
        }
        statusLabel.text = "完整直链 · " + (detail["length"] as? String ?? "")
        playerView.load(url: vid, title: item.title)
    }

    private func firstVideoURL() -> String {
        func s(_ k: String) -> String {
            if let v = detail[k] as? String { return v }
            return ""
        }
        if !s("video_download").isEmpty { return build(s("video_download"), kind: "video") }
        if !s("video_hls").isEmpty { return build(s("video_hls"), kind: "hls") }
        if !s("video_hls_h265").isEmpty { return build(s("video_hls_h265"), kind: "hls") }
        let vf = s("video_file")
        if !vf.isEmpty && vf != s("video_download") { return build(vf, kind: "video") }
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

import UIKit
import AVFoundation
import MediaPlayer

/// 进度条：点按轨道任意位置直接跳转（对齐安卓 SeekBar），之后仍可拖动。
final class ONESlider: UISlider {
    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        guard isEnabled else { return super.beginTracking(touch, with: event) }
        jump(to: touch)
        sendActions(for: .touchDown)
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        jump(to: touch)
        sendActions(for: .valueChanged)
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        sendActions(for: .touchUpInside)
    }

    override func cancelTracking(with event: UIEvent?) {
        sendActions(for: .touchCancel)
    }

    private func jump(to touch: UITouch) {
        let track = trackRect(forBounds: bounds)
        let thumb = thumbRect(forBounds: bounds, trackRect: track, value: value)
        let half = max(0, thumb.width / 2)
        let minX = track.minX + half
        let maxX = track.maxX - half
        guard maxX > minX else { return }
        let x = min(max(touch.location(in: self).x, minX), maxX)
        let frac = Float((x - minX) / (maxX - minX))
        value = minimumValue + frac * (maximumValue - minimumValue)
    }
}

protocol ONEPlayerDelegate: AnyObject {
    func playerRequestFullscreen(_ p: ONEPlayerView)
    func playerRequestSubtitle(_ p: ONEPlayerView)
    func playerRequestExitFullscreen(_ p: ONEPlayerView)
}

/// 播放器组件：AVPlayer + 控制层 + 手势 + 字幕层。
final class ONEPlayerView: UIView, UIGestureRecognizerDelegate {

    weak var delegate: ONEPlayerDelegate?

    let player = AVPlayer()
    private let videoWrap = UIView()
    private let videoLayer = AVPlayerLayer()
    private var timeObserver: Any?

    private let subtitleLabel = UILabel()
    private let controls = UIView()
    private let titleLabel = UILabel()
    private let infoLabel = UILabel()
    private let playBtn = UIButton(type: .system)
    private let smallPlay = UIButton(type: .system)
    private let backBtn = UIButton(type: .system)
    private let fwdBtn = UIButton(type: .system)
    private let fullBtn = UIButton(type: .system)
    private let speedBtn = UIButton(type: .system)
    private let modeBtn = UIButton(type: .system)
    private let loopBtn = UIButton(type: .system)
    private let lockBtn = UIButton(type: .system)
    private let subBtn = UIButton(type: .system)
    private let slider = ONESlider()
    private let timeLabel = UILabel()
    private let totalLabel = UILabel()
    private let hintLabel = UILabel()
    private let volumeView = MPVolumeView()

    private var urlString = ""
    private var seekBaseTime: Double = 0
    private var isSeeking = false
    private var locked = false
    private var looping = false
    private var speedIndex = 2
    private let speeds: [Float] = [0.5, 0.75, 1, 1.25, 1.5, 2, 3]
    private let modes = ["适应", "裁剪", "拉伸"]
    private var modeIndex = 0
    private var hideTimer: Timer?
    private var controlsVisible = true
    private var brightnessBase: CGFloat = UIScreen.main.brightness
    private var boosting = false
    private var speedBeforeBoost: Float = 1
    private var durationMs: Double = 0
    private var endObserver: NSObjectProtocol?
    private var statusObserver: NSKeyValueObservation?

    // 字幕
    var subtitleTrack: ONESubtitles?
    var subtitleOffset: Int = 0
    private var subtitleSize: CGFloat = 20
    private var subtitleAnchor = 0            // 0 底部 1 居中 2 顶部
    private var subtitleOutline = true
    private var subtitleBackground = true
    private(set) var titleText = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    deinit {
        if let o = timeObserver { player.removeTimeObserver(o) }
        if let e = endObserver { NotificationCenter.default.removeObserver(e) }
    }

    private func setup() {
        backgroundColor = .black
        addSubview(videoWrap)
        videoWrap.frame = bounds
        videoWrap.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        videoLayer.player = player
        videoLayer.videoGravity = .resizeAspect
        videoWrap.layer.addSublayer(videoLayer)

        // 字幕层
        subtitleLabel.numberOfLines = 0
        subtitleLabel.textAlignment = .center
        subtitleLabel.textColor = .white
        subtitleLabel.font = UIFont.boldSystemFont(ofSize: subtitleSize)
        subtitleLabel.isHidden = true
        addSubview(subtitleLabel)

        // 控制层
        controls.backgroundColor = UIColor(white: 0, alpha: 0.28)
        addSubview(controls)

        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 15)
        titleLabel.lineBreakMode = .byTruncatingTail
        controls.addSubview(titleLabel)

        infoLabel.textColor = UIColor(white: 0.75, alpha: 1)
        infoLabel.font = .systemFont(ofSize: 12)
        infoLabel.textAlignment = .right
        controls.addSubview(infoLabel)

        configureButton(playBtn, "❚❚", size: 30)
        playBtn.backgroundColor = UIColor(red: 0.18, green: 0.49, blue: 1.0, alpha: 1)
        playBtn.layer.cornerRadius = 34
        controls.addSubview(playBtn)
        playBtn.addTarget(self, action: #selector(togglePlay), for: .touchUpInside)

        configureButton(backBtn, "↺10", size: 16)
        controls.addSubview(backBtn)
        backBtn.addTarget(self, action: #selector(back10), for: .touchUpInside)

        configureButton(fwdBtn, "↻10", size: 16)
        controls.addSubview(fwdBtn)
        fwdBtn.addTarget(self, action: #selector(fwd10), for: .touchUpInside)

        configureButton(smallPlay, "❚❚", size: 16)
        controls.addSubview(smallPlay)
        smallPlay.addTarget(self, action: #selector(togglePlay), for: .touchUpInside)

        timeLabel.textColor = .white
        timeLabel.font = .systemFont(ofSize: 12)
        controls.addSubview(timeLabel)

        totalLabel.textColor = .white
        totalLabel.font = .systemFont(ofSize: 12)
        controls.addSubview(totalLabel)

        slider.minimumTrackTintColor = UIColor(red: 0.18, green: 0.49, blue: 1.0, alpha: 1)
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)
        slider.addTarget(self, action: #selector(sliderStart), for: .touchDown)
        slider.addTarget(self, action: #selector(sliderEnd), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        controls.addSubview(slider)

        configureButton(fullBtn, "全屏", size: 14)
        controls.addSubview(fullBtn)
        fullBtn.addTarget(self, action: #selector(tapFull), for: .touchUpInside)

        configureButton(speedBtn, "倍速 1×", size: 12)
        controls.addSubview(speedBtn)
        speedBtn.addTarget(self, action: #selector(tapSpeed), for: .touchUpInside)

        configureButton(modeBtn, "适应", size: 12)
        controls.addSubview(modeBtn)
        modeBtn.addTarget(self, action: #selector(tapMode), for: .touchUpInside)

        configureButton(loopBtn, "循环 关", size: 12)
        controls.addSubview(loopBtn)
        loopBtn.addTarget(self, action: #selector(tapLoop), for: .touchUpInside)

        configureButton(lockBtn, "锁定", size: 12)
        controls.addSubview(lockBtn)
        lockBtn.addTarget(self, action: #selector(tapLock), for: .touchUpInside)

        configureButton(subBtn, "字幕", size: 12)
        controls.addSubview(subBtn)
        subBtn.addTarget(self, action: #selector(tapSub), for: .touchUpInside)

        hintLabel.textColor = .white
        hintLabel.font = .systemFont(ofSize: 16)
        hintLabel.textAlignment = .center
        hintLabel.backgroundColor = UIColor(white: 0, alpha: 0.7)
        hintLabel.isHidden = true
        addSubview(hintLabel)

        volumeView.alpha = 0.01
        addSubview(volumeView)

        // 手势
        let tap = UITapGestureRecognizer(target: self, action: #selector(onTap))
        tap.numberOfTapsRequired = 1
        addGestureRecognizer(tap)

        let dbl = UITapGestureRecognizer(target: self, action: #selector(onDoubleTap))
        dbl.numberOfTapsRequired = 2
        addGestureRecognizer(dbl)
        tap.require(toFail: dbl)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(onPan(_:)))
        pan.delegate = self
        addGestureRecognizer(pan)

        let long = UILongPressGestureRecognizer(target: self, action: #selector(onLong(_:)))
        long.minimumPressDuration = 0.55
        addGestureRecognizer(long)

        titleLabel.text = ""
    }

    private func configureButton(_ b: UIButton, _ title: String, size: CGFloat) {
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = UIFont.boldSystemFont(ofSize: size)
        b.backgroundColor = UIColor(white: 0.15, alpha: 0.85)
        b.layer.cornerRadius = 16
        b.clipsToBounds = true
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        videoWrap.frame = bounds
        videoLayer.frame = videoWrap.bounds

        let w = bounds.width, h = bounds.height
        let pad: CGFloat = 12

        subtitleLabel.frame = CGRect(x: pad, y: h - 84 - subtitleSize * 3,
                                     width: w - pad * 2, height: subtitleSize * 3)
        if subtitleAnchor == 1 {
            subtitleLabel.frame = CGRect(x: pad, y: (h - subtitleSize * 3) / 2,
                                         width: w - pad * 2, height: subtitleSize * 3)
        } else if subtitleAnchor == 2 {
            subtitleLabel.frame = CGRect(x: pad, y: 56, width: w - pad * 2, height: subtitleSize * 3)
        }

        controls.frame = bounds
        titleLabel.frame = CGRect(x: pad, y: 14, width: w * 0.55, height: 20)
        infoLabel.frame = CGRect(x: w * 0.5, y: 14, width: w * 0.5 - pad, height: 20)

        let cs = max(34, min(64, h * 0.16))
        playBtn.frame = CGRect(x: (w - cs) / 2, y: (h - cs) / 2 - 10, width: cs, height: cs)
        playBtn.layer.cornerRadius = cs / 2

        let bs: CGFloat = 40
        backBtn.frame = CGRect(x: playBtn.frame.minX - bs - 24, y: playBtn.frame.midY - bs / 2,
                               width: 60, height: bs)
        fwdBtn.frame = CGRect(x: playBtn.frame.maxX + 24, y: playBtn.frame.midY - bs / 2,
                              width: 60, height: bs)

        let by = h - 40
        smallPlay.frame = CGRect(x: pad, y: by, width: 38, height: 30)
        timeLabel.frame = CGRect(x: smallPlay.frame.maxX + 4, y: by, width: 52, height: 30)
        fullBtn.frame = CGRect(x: w - pad - 70, y: by, width: 70, height: 30)
        totalLabel.frame = CGRect(x: fullBtn.frame.minX - 52, y: by, width: 52, height: 30)
        slider.frame = CGRect(x: timeLabel.frame.maxX + 4, y: by + 1,
                              width: max(20, totalLabel.frame.minX - timeLabel.frame.maxX - 8),
                              height: 30)

        let ty = h - 72
        var tx = pad
        speedBtn.sizeToFit()
        speedBtn.frame = CGRect(x: tx, y: ty, width: max(58, speedBtn.frame.width + 16), height: 24)
        tx = speedBtn.frame.maxX + 6
        modeBtn.sizeToFit()
        modeBtn.frame = CGRect(x: tx, y: ty, width: max(48, modeBtn.frame.width + 16), height: 24)
        tx = modeBtn.frame.maxX + 6
        loopBtn.sizeToFit()
        loopBtn.frame = CGRect(x: tx, y: ty, width: max(60, loopBtn.frame.width + 16), height: 24)
        tx = loopBtn.frame.maxX + 6
        lockBtn.sizeToFit()
        lockBtn.frame = CGRect(x: tx, y: ty, width: max(46, lockBtn.frame.width + 16), height: 24)
        tx = lockBtn.frame.maxX + 6
        subBtn.sizeToFit()
        subBtn.frame = CGRect(x: tx, y: ty, width: max(46, subBtn.frame.width + 16), height: 24)

        hintLabel.frame = CGRect(x: (w - 200) / 2, y: h / 2 - 60, width: 200, height: 36)
    }

    // MARK: 播放

    func load(url: String, title: String) {
        urlString = url
        titleLabel.text = title
        titleText = title
        let item = AVPlayerItem(url: URL(string: url)!)
        player.replaceCurrentItem(with: item)
        setupObservers()
        player.play()
        updatePlayButton()
        scheduleHide()
    }

    private func setupObservers() {
        if let o = timeObserver { player.removeTimeObserver(o) }
        if let e = endObserver { NotificationCenter.default.removeObserver(e) }

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] t in
            guard let self = self else { return }
            if self.isSeeking { return }
            let sec = CMTimeGetSeconds(t)
            if sec.isFinite {
                self.slider.value = Float(sec)
                self.timeLabel.text = fmtTime(Int(sec * 1000))
            }
            let dur = CMTimeGetSeconds(self.player.currentItem?.duration ?? .zero)
            if dur.isFinite && dur > 0 {
                self.durationMs = dur * 1000
                self.slider.maximumValue = Float(dur)
                self.totalLabel.text = fmtTime(Int(dur * 1000))
            }
            self.refreshSubtitle()
            self.refreshInfo()
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            if self.looping {
                self.player.seek(to: .zero)
                self.player.play()
            } else {
                self.updatePlayButton()
            }
        }
    }

    private func refreshInfo() {
        guard let item = player.currentItem else { return }
        var parts: [String] = []
        let sz = item.presentationSize
        if sz.width > 0 {
            parts.append("\(Int(sz.width))x\(Int(sz.height))")
        }
        if urlString.contains("h265") || urlString.contains("hevc") { parts.append("H.265") }
        else if urlString.contains("h264") { parts.append("H.264") }
        if urlString.contains(".m3u8") { parts.append("HLS") }
        else if urlString.contains(".mp4") { parts.append("MP4") }
        infoLabel.text = parts.joined(separator: " · ")
    }

    // MARK: 控制

    @objc private func togglePlay() {
        if locked { showHint("已锁定，双击画面解锁"); return }
        if player.rate == 0 {
            player.play()
            player.rate = speeds[speedIndex]
        } else {
            player.pause()
        }
        updatePlayButton()
        showControls()
    }

    private func updatePlayButton() {
        let playing = player.rate != 0 && player.error == nil
        playBtn.setTitle(playing ? "❚❚" : "▶", for: .normal)
        smallPlay.setTitle(playing ? "❚❚" : "▶", for: .normal)
    }

    @objc private func back10() { seek(by: -10) }
    @objc private func fwd10() { seek(by: 10) }

    private func seek(by sec: Double) {
        let cur = CMTimeGetSeconds(player.currentTime())
        let dur = CMTimeGetSeconds(player.currentItem?.duration ?? .zero)
        let t = max(0, min(dur.isFinite ? dur : cur + sec, cur + sec))
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600))
        showHint((sec < 0 ? "« 10 秒" : "10 秒 »") + "  " + fmtTime(Int(t * 1000)))
    }

    @objc private func sliderStart() { isSeeking = true }
    @objc private func sliderEnd() {
        isSeeking = false
        player.seek(to: CMTime(seconds: Double(slider.value), preferredTimescale: 600))
        showControls()
    }
    @objc private func sliderChanged() {
        if isSeeking { timeLabel.text = fmtTime(Int(slider.value * 1000)) }
    }

    @objc private func tapFull() {
        if locked { showHint("已锁定，双击画面解锁"); return }
        delegate?.playerRequestFullscreen(self)
    }
    @objc private func tapSub() {
        if locked { showHint("已锁定，双击画面解锁"); return }
        delegate?.playerRequestSubtitle(self)
    }

    @objc private func tapSpeed() {
        if locked { return }
        speedIndex = (speedIndex + 1) % speeds.count
        let s = speeds[speedIndex]
        speedBtn.setTitle("倍速 \(trim(s))×", for: .normal)
        if player.rate != 0 { player.rate = s }
        showHint("倍速 \(trim(s))×")
    }

    private func trim(_ f: Float) -> String {
        let s = String(format: "%.2f", f)
        var r = s
        while r.hasSuffix("0") { r.removeLast() }
        if r.hasSuffix(".") { r.removeLast() }
        return r
    }

    @objc private func tapMode() {
        if locked { return }
        modeIndex = (modeIndex + 1) % modes.count
        modeBtn.setTitle(modes[modeIndex], for: .normal)
        switch modeIndex {
        case 0: videoLayer.videoGravity = .resizeAspect
        case 1: videoLayer.videoGravity = .resizeAspectFill
        default: videoLayer.videoGravity = .resize
        }
    }

    @objc private func tapLoop() {
        if locked { return }
        looping.toggle()
        loopBtn.setTitle(looping ? "循环 开" : "循环 关", for: .normal)
    }

    @objc private func tapLock() {
        locked = !locked
        lockBtn.setTitle(locked ? "解锁" : "锁定", for: .normal)
        if locked {
            hideControlsNow()
            showHint("已锁定，双击画面解锁")
        } else {
            showControls()
            showHint("已解锁")
        }
    }

    // MARK: 手势

    @objc private func onTap() {
        if locked { showHint("已锁定，双击画面解锁"); return }
        if controlsVisible { hideControlsNow() } else { showControls() }
    }

    @objc private func onDoubleTap() {
        if locked { toggleLockUnlock(); return }
        togglePlay()
    }

    private func toggleLockUnlock() {
        locked = false
        lockBtn.setTitle("锁定", for: .normal)
        showControls()
        showHint("已解锁")
    }

    @objc private func onLong(_ g: UILongPressGestureRecognizer) {
        if locked { return }
        if g.state == .began {
            boosting = true
            speedBeforeBoost = speeds[speedIndex]
            player.rate = 3
            showHint("3× 快进中，松手恢复")
        } else if g.state == .ended || g.state == .cancelled || g.state == .failed {
            if boosting {
                boosting = false
                player.rate = speedBeforeBoost
            }
        }
    }

    @objc private func onPan(_ g: UIPanGestureRecognizer) {
        if locked || boosting { return }
        let loc = g.location(in: self)

        switch g.state {
        case .began:
            seekBaseTime = CMTimeGetSeconds(player.currentTime())
            brightnessBase = UIScreen.main.brightness
            panSeekTarget = nil
        case .changed:
            let t = g.translation(in: self)
            if abs(t.x) > abs(t.y) {
                let dur = CMTimeGetSeconds(player.currentItem?.duration ?? .zero)
                let delta = Double(t.x / bounds.width) * (dur.isFinite ? dur : 0)
                let target = max(0, min(dur.isFinite ? dur : seekBaseTime, seekBaseTime + delta))
                showHint("进度 \(fmtTime(Int(target * 1000))) / \(fmtTime(Int((dur.isFinite ? dur : 0) * 1000)))")
                slider.value = Float(target)
                timeLabel.text = fmtTime(Int(target * 1000))
                panSeekTarget = target
            } else if loc.x < bounds.width / 2 {
                let d = -t.y / bounds.height
                let v = max(0.05, min(1, brightnessBase + d))
                UIScreen.main.brightness = v
                showHint("亮度 \(Int(v * 100))%")
            } else {
                let d = -t.y / bounds.height
                setVolumeDelta(d)
            }
            g.setTranslation(.zero, in: self)
        case .ended:
            if let target = panSeekTarget {
                player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
                timeLabel.text = fmtTime(Int(target * 1000))
                panSeekTarget = nil
            }
            showControls()
        case .cancelled, .failed:
            panSeekTarget = nil
            showControls()
        default: break
        }
    }

    private var panStartTime: Double = 0
    private var panSeekTarget: Double?

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        return true
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // 控制条上的触摸（拖动进度、点按钮）不触发画面手势
        if controlsVisible, let v = touch.view, v.isDescendant(of: controls), v !== controls {
            return false
        }
        return true
    }

    private func setVolumeDelta(_ d: CGFloat) {
        if let s = volumeView.subviews.compactMap({ $0 as? UISlider }).first {
            let nv = max(0, min(1, s.value + Float(d)))
            s.value = nv
            showHint("音量 \(Int(nv * 100))%")
        }
    }

    // MARK: 字幕

    func setSubtitle(_ t: ONESubtitles?) {
        subtitleTrack = t
        if let t = t, !t.isEmpty {
            subBtn.setTitle("字幕 \(t.format)", for: .normal)
            showHint("已载入字幕 \(t.cues.count) 条（\(t.format)）")
        } else {
            subBtn.setTitle("字幕", for: .normal)
            subtitleLabel.isHidden = true
            showHint("字幕已关闭")
        }
        refreshSubtitle()
    }

    func setSubtitleOffset(_ ms: Int) {
        subtitleOffset = ms
        showHint("字幕偏移 \(ms >= 0 ? "+" : "")\(Double(ms) / 1000.0)s")
        refreshSubtitle()
    }

    func setSubtitleStyle(size: CGFloat? = nil, anchor: Int? = nil,
                          outline: Bool? = nil, background: Bool? = nil) {
        if let s = size { subtitleSize = s; subtitleLabel.font = .boldSystemFont(ofSize: s) }
        if let a = anchor { subtitleAnchor = a }
        if let o = outline { subtitleOutline = o }
        if let b = background { subtitleBackground = b }
        setNeedsLayout()
        refreshSubtitle()
    }

    var subtitleSizeValue: CGFloat { subtitleSize }
    var subtitleAnchorValue: Int { subtitleAnchor }
    var subtitleOutlineValue: Bool { subtitleOutline }
    var subtitleBackgroundValue: Bool { subtitleBackground }

    private func refreshSubtitle() {
        guard let t = subtitleTrack, !t.isEmpty else {
            subtitleLabel.isHidden = true
            return
        }
        let pos = Int(CMTimeGetSeconds(player.currentTime()) * 1000)
        let cues = t.active(pos, offset: subtitleOffset)
        if cues.isEmpty {
            subtitleLabel.isHidden = true
            return
        }
        let text = cues.map { $0.text }.joined(separator: "\n")
        subtitleLabel.isHidden = false
        let attr = NSMutableAttributedString(string: text)
        let color = UIColor.white
        let stroke = subtitleOutline ? -3.0 : 0.0
        attr.addAttributes([
            .foregroundColor: color,
            .strokeColor: UIColor.black,
            .strokeWidth: stroke,
            .font: UIFont.boldSystemFont(ofSize: subtitleSize)
        ], range: NSRange(location: 0, length: attr.length))
        subtitleLabel.attributedText = attr
        subtitleLabel.backgroundColor = subtitleBackground
            ? UIColor(white: 0, alpha: 0.45) : .clear
        subtitleLabel.numberOfLines = 0
    }

    // MARK: 控件显隐

    func showControls() {
        controls.isHidden = false
        controls.alpha = 1
        controlsVisible = true
        scheduleHide()
    }

    func hideControlsNow() {
        controls.isHidden = true
        controlsVisible = false
        hideTimer?.invalidate()
        hideTimer = nil
    }

    private func scheduleHide() {
        hideTimer?.invalidate()
        if locked { return }
        hideTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            if self.player.rate != 0 {
                self.hideControlsNow()
            }
        }
    }

    private var hintTimer: Timer?

    func showHint(_ text: String) {
        hintLabel.text = "  " + text + "  "
        hintLabel.sizeToFit()
        hintLabel.isHidden = false
        hintLabel.alpha = 1
        let f = hintLabel.frame
        hintLabel.frame = CGRect(x: (bounds.width - f.width) / 2, y: bounds.height / 2 - 60,
                                 width: f.width, height: f.height)
        hintTimer?.invalidate()
        hintTimer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: false) { [weak self] _ in
            self?.hintLabel.isHidden = true
        }
    }

    // MARK: 对外

    func pause() {
        player.pause()
        updatePlayButton()
    }

    func setFullscreenUI(_ on: Bool) {
        fullBtn.setTitle(on ? "退出" : "全屏", for: .normal)
    }

    func isPlaying() -> Bool { player.rate != 0 }
    func currentMs() -> Int { Int(CMTimeGetSeconds(player.currentTime()) * 1000) }
    func duration() -> Int { Int(durationMs) }
    var currentURL: String { urlString }

    /// 从指定毫秒续播（全屏切换用）。
    func seek(to ms: Int) {
        player.seek(to: CMTime(seconds: Double(ms) / 1000.0, preferredTimescale: 600))
    }
}

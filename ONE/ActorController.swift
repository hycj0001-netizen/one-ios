import UIKit

// MARK: - 演员作品行

final class ActorWorkRow: UIView {
    private let thumb = UIImageView()
    private let titleLabel = UILabel()
    private let metaLabel = UILabel()
    private var thumbPath = ""
    var onTap: (() -> Void)?

    init(item: ONEItem) {
        super.init(frame: .zero)
        backgroundColor = .clear

        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 10
        thumb.backgroundColor = UIColor(red: 0.10, green: 0.12, blue: 0.15, alpha: 1)

        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 16, weight: .medium)
        titleLabel.numberOfLines = 3

        metaLabel.textColor = UIColor(red: 0.40, green: 0.44, blue: 0.49, alpha: 1)
        metaLabel.font = .systemFont(ofSize: 12)

        let col = UIStackView(arrangedSubviews: [titleLabel, metaLabel])
        col.axis = .vertical
        col.spacing = 4
        col.alignment = .fill

        let row = UIStackView(arrangedSubviews: [thumb, col])
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 10
        addSubview(row)

        row.translatesAutoresizingMaskIntoConstraints = false
        thumb.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            thumb.widthAnchor.constraint(equalToConstant: 104),
            thumb.heightAnchor.constraint(equalToConstant: 104)
        ])

        fill(item)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }

    required init?(coder: NSCoder) { fatalError() }

    private func fill(_ item: ONEItem) {
        titleLabel.text = item.title
        metaLabel.text = item.meta
        thumbPath = item.thumb
        if item.thumb.isEmpty { return }
        let path = item.thumb
        ONEImageLoader.shared.load(path) { [weak self] img in
            guard let self = self, self.thumbPath == path else { return }
            self.thumb.image = img
        }
    }

    @objc private func tapped() { onTap?() }
}

// MARK: - 演员详情页（对齐安卓 renderActor）

final class ActorController: UIViewController, UIScrollViewDelegate {
    private let actor: ONEItem
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let coverWrap = UIView()
    private let cover = UIImageView()
    private let nameLabel = UILabel()
    private let countLabel = UILabel()
    private let followBtn = UIButton(type: .system)
    private let bioLabel = UILabel()
    private let sortBar = UIStackView()
    private let byDate = UIButton(type: .system)
    private let byHot = UIButton(type: .system)
    private let worksStack = UIStackView()
    private let emptyLabel = UILabel()

    private var works: [ONEItem] = []
    private var page = 0
    private var loading = false
    private var noMore = false
    private var sort = "published_at"
    private var articleNum = 0
    private var coverHeight: NSLayoutConstraint?
    private var profileLoaded = false

    init(actor: ONEItem) {
        self.actor = actor
        super.init(nibName: nil, bundle: nil)
        self.title = actor.title
    }

    required init?(coder: NSCoder) { fatalError() }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        navigationItem.title = actor.title
        buildUI()
        paintSort()
        loadProfile()
        loadWorks(reset: true)
    }

    private func buildUI() {
        view.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.delegate = self
        scroll.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 8
        stack.alignment = .fill
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 12, left: 12, bottom: 30, right: 12)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor)
        ])

        // 封面：宽度 62%，高度按比例，最高 42% 屏高
        cover.contentMode = .scaleAspectFit
        cover.clipsToBounds = true
        cover.layer.cornerRadius = 10
        cover.backgroundColor = UIColor(red: 0.10, green: 0.12, blue: 0.15, alpha: 1)
        coverWrap.addSubview(cover)
        cover.translatesAutoresizingMaskIntoConstraints = false
        cover.centerXAnchor.constraint(equalTo: coverWrap.centerXAnchor).isActive = true
        cover.topAnchor.constraint(equalTo: coverWrap.topAnchor).isActive = true
        cover.bottomAnchor.constraint(equalTo: coverWrap.bottomAnchor).isActive = true
        cover.widthAnchor.constraint(equalTo: coverWrap.widthAnchor, multiplier: 0.62).isActive = true
        let ch = cover.heightAnchor.constraint(equalToConstant: 220)
        ch.isActive = true
        coverHeight = ch
        stack.addArrangedSubview(coverWrap)

        // 名字 + 关注
        nameLabel.textColor = .white
        nameLabel.font = .boldSystemFont(ofSize: 22)
        nameLabel.numberOfLines = 2
        nameLabel.text = actor.title
        followBtn.setTitle("＋ 关注", for: .normal)
        followBtn.setTitleColor(.white, for: .normal)
        followBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        followBtn.contentEdgeInsets = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        followBtn.backgroundColor = UIColor(white: 0.16, alpha: 1)
        followBtn.layer.cornerRadius = 16
        followBtn.setContentHuggingPriority(.required, for: .horizontal)
        followBtn.setContentCompressionResistancePriority(.required, for: .horizontal)
        followBtn.addTarget(self, action: #selector(tapFollow), for: .touchUpInside)

        let head = UIStackView(arrangedSubviews: [nameLabel, followBtn])
        head.axis = .horizontal
        head.alignment = .center
        head.spacing = 10
        stack.addArrangedSubview(head)

        countLabel.textColor = UIColor(red: 0.47, green: 0.50, blue: 0.55, alpha: 1)
        countLabel.font = .systemFont(ofSize: 13)
        countLabel.text = "共 \(works.count) 部作品"
        stack.addArrangedSubview(countLabel)

        bioLabel.textColor = UIColor(red: 0.72, green: 0.76, blue: 0.81, alpha: 1)
        bioLabel.font = .systemFont(ofSize: 14)
        bioLabel.numberOfLines = 0
        bioLabel.text = "读取简介…"
        stack.addArrangedSubview(bioLabel)

        let worksTitle = UILabel()
        worksTitle.text = "作品"
        worksTitle.textColor = UIColor(red: 0.60, green: 0.64, blue: 0.68, alpha: 1)
        worksTitle.font = .systemFont(ofSize: 13, weight: .medium)
        stack.setCustomSpacing(18, after: bioLabel)
        stack.addArrangedSubview(worksTitle)

        byDate.setTitle("按发布时间", for: .normal)
        byHot.setTitle("按最受欢迎", for: .normal)
        for b in [byDate, byHot] {
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            b.backgroundColor = UIColor(white: 0.12, alpha: 1)
            b.layer.cornerRadius = 8
        }
        byDate.addTarget(self, action: #selector(tapDate), for: .touchUpInside)
        byHot.addTarget(self, action: #selector(tapHot), for: .touchUpInside)
        sortBar.axis = .horizontal
        sortBar.spacing = 8
        sortBar.distribution = .fillEqually
        sortBar.addArrangedSubview(byDate)
        sortBar.addArrangedSubview(byHot)
        stack.addArrangedSubview(sortBar)

        worksStack.axis = .vertical
        worksStack.spacing = 0
        worksStack.alignment = .fill
        stack.addArrangedSubview(worksStack)

        emptyLabel.text = "该排序下没有作品"
        emptyLabel.textColor = UIColor(red: 0.47, green: 0.50, blue: 0.55, alpha: 1)
        emptyLabel.font = .systemFont(ofSize: 14)
        emptyLabel.textAlignment = .center
        emptyLabel.isHidden = true
        stack.addArrangedSubview(emptyLabel)

        if !actor.thumb.isEmpty {
            loadCover(actor.thumb)
        }
    }

    private func paintSort() {
        let d = (sort == "published_at")
        byDate.setTitleColor(d ? .white : UIColor(red: 0.47, green: 0.50, blue: 0.55, alpha: 1), for: .normal)
        byDate.backgroundColor = d ? UIColor(red: 0.18, green: 0.49, blue: 1.0, alpha: 1) : UIColor(white: 0.12, alpha: 1)
        byHot.setTitleColor(d ? UIColor(red: 0.47, green: 0.50, blue: 0.55, alpha: 1) : .white, for: .normal)
        byHot.backgroundColor = d ? UIColor(white: 0.12, alpha: 1) : UIColor(red: 0.18, green: 0.49, blue: 1.0, alpha: 1)
    }

    private func loadCover(_ path: String) {
        ONEImageLoader.shared.load(path) { [weak self] img in
            guard let self = self, let img = img, img.size.width > 0 else { return }
            self.cover.image = img
            let w = UIScreen.main.bounds.width * 0.62
            let maxH = UIScreen.main.bounds.height * 0.42
            let h = min(max(w * img.size.height / img.size.width, 60), maxH)
            self.coverHeight?.constant = h
        }
    }

    private func loadProfile() {
        let aid = actor.id
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            ONEApi.shared.bootstrap()
            let d = ONEApi.shared.actorDetail(aid)
            DispatchQueue.main.async {
                guard let self = self, !d.isEmpty else { return }
                self.profileLoaded = true
                let name = d["main_name"] as? String ?? ""
                if !name.isEmpty {
                    self.nameLabel.text = name
                    self.navigationItem.title = name
                    self.title = name
                }
                let desc = d["desc"] as? String ?? ""
                self.bioLabel.text = desc.isEmpty ? "暂无简介" : desc
                if let n = d["article_num"] as? Int, n > 0 {
                    self.articleNum = n
                    self.updateCount()
                }
                let thumb = d["thumb"] as? String ?? ""
                if !thumb.isEmpty { self.loadCover(thumb) }
            }
        }
    }

    private func updateCount() {
        let n = articleNum > 0 ? articleNum : works.count
        countLabel.text = "共 \(n) 部作品"
    }

    private func loadWorks(reset: Bool) {
        if loading { return }
        if !reset && noMore { return }
        loading = true
        let p = reset ? 1 : page + 1
        let aid = actor.id
        let s = sort
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            ONEApi.shared.bootstrap()
            let got = ONEApi.shared.actorArticles(aid, page: p, size: 20, sort: s)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.loading = false
                if reset {
                    self.works.removeAll()
                    for v in self.worksStack.arrangedSubviews {
                        self.worksStack.removeArrangedSubview(v)
                        v.removeFromSuperview()
                    }
                }
                if got.isEmpty {
                    self.noMore = true
                    self.emptyLabel.isHidden = !self.works.isEmpty
                    self.updateCount()
                    return
                }
                self.page = p
                self.works.append(contentsOf: got)
                self.appendRows(got)
                self.emptyLabel.isHidden = true
                self.updateCount()
            }
        }
    }

    private func appendRows(_ got: [ONEItem]) {
        for it in got {
            let row = ActorWorkRow(item: it)
            row.onTap = { [weak self] in
                guard let self = self else { return }
                let d = DetailController(item: it)
                self.navigationController?.pushViewController(d, animated: true)
            }
            worksStack.addArrangedSubview(row)
        }
    }

    @objc private func tapFollow() {
        let followed = (followBtn.title(for: .normal) ?? "").contains("已")
        followBtn.setTitle(followed ? "＋ 关注" : "已关注", for: .normal)
        followBtn.setTitleColor(followed ? .white : UIColor(red: 0.60, green: 0.64, blue: 0.68, alpha: 1),
                                for: .normal)
    }

    @objc private func tapDate() { setSort("published_at") }
    @objc private func tapHot() { setSort("like_number") }

    private func setSort(_ s: String) {
        if s == sort { return }
        sort = s
        noMore = false
        page = 0
        paintSort()
        loadWorks(reset: true)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let y = scrollView.contentOffset.y
        let h = scrollView.contentSize.height - scrollView.bounds.height
        if y > h - 400 && !loading && !noMore {
            loadWorks(reset: false)
        }
    }
}

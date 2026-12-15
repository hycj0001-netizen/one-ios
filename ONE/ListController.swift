import UIKit

private enum ListRow {
    case date(String)
    case item(ONEItem)
}

// MARK: - 首页大图卡片（对齐安卓 HomeAdapter）

final class HomeCardCell: UITableViewCell {
    private let thumb = UIImageView()
    private let titleLabel = UILabel()
    private let descLabel = UILabel()
    private let metaLabel = UILabel()
    private let stack = UIStackView()
    private var thumbPath = ""
    private var ratio: CGFloat = 0.75
    private var ratioConstraint: NSLayoutConstraint?
    var onHeightChange: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .black
        contentView.backgroundColor = .black
        selectionStyle = .none

        thumb.contentMode = .scaleAspectFit
        thumb.clipsToBounds = true
        thumb.backgroundColor = UIColor(red: 0.10, green: 0.12, blue: 0.15, alpha: 1)

        titleLabel.textColor = .white
        titleLabel.font = .boldSystemFont(ofSize: 18)
        titleLabel.numberOfLines = 3

        descLabel.textColor = UIColor(red: 0.60, green: 0.64, blue: 0.68, alpha: 1)
        descLabel.font = .systemFont(ofSize: 14)
        descLabel.numberOfLines = 2

        metaLabel.textColor = UIColor(red: 0.40, green: 0.44, blue: 0.49, alpha: 1)
        metaLabel.font = .systemFont(ofSize: 12)

        stack.axis = .vertical
        stack.spacing = 6
        stack.alignment = .fill
        stack.addArrangedSubview(thumb)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(descLabel)
        stack.addArrangedSubview(metaLabel)
        stack.setCustomSpacing(10, after: thumb)
        contentView.addSubview(stack)

        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -18)
        ])

        ratioConstraint = thumb.heightAnchor.constraint(equalTo: thumb.widthAnchor, multiplier: ratio)
        ratioConstraint?.isActive = true
    }

    required init?(coder: NSCoder) { fatalError() }

    func fill(_ item: ONEItem) {
        titleLabel.text = item.title
        let d = item.desc
        descLabel.text = d
        descLabel.isHidden = (d.isEmpty || d == item.title)
        metaLabel.text = item.meta
        thumb.image = nil
        thumbPath = item.thumb
        setRatio(0.75, notify: false)
        if item.thumb.isEmpty { return }
        let path = item.thumb
        ONEImageLoader.shared.load(path) { [weak self] img in
            guard let self = self, self.thumbPath == path, let img = img else { return }
            self.thumb.image = img
            if img.size.width > 0 {
                let r = max(0.4, min(1.8, img.size.height / img.size.width))
                self.setRatio(r, notify: true)
            }
        }
    }

    private func setRatio(_ r: CGFloat, notify: Bool) {
        if abs(r - ratio) < 0.01 { return }
        ratio = r
        ratioConstraint?.isActive = false
        ratioConstraint = thumb.heightAnchor.constraint(equalTo: thumb.widthAnchor, multiplier: r)
        ratioConstraint?.isActive = true
        if notify { onHeightChange?() }
    }
}

// MARK: - 日期分组头（首页）

final class DateHeaderCell: UITableViewCell {
    private let label = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .black
        contentView.backgroundColor = .black
        selectionStyle = .none

        label.textColor = UIColor(red: 0.47, green: 0.50, blue: 0.55, alpha: 1)
        label.font = .systemFont(ofSize: 14, weight: .medium)
        contentView.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            label.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            label.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6)
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func fill(_ s: String) { label.text = s }
}

// MARK: - 左图右文（发现 / 点播 / 收藏，对齐安卓 FindAdapter）

final class ItemCell: UITableViewCell {
    private let thumb = UIImageView()
    private let titleLabel = UILabel()
    private let descLabel = UILabel()
    private let metaLabel = UILabel()
    private let col = UIStackView()
    private let row = UIStackView()
    private var thumbPath = ""
    private var ratio: CGFloat = 0.75
    private var ratioConstraint: NSLayoutConstraint?
    var onHeightChange: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .black
        contentView.backgroundColor = .black
        selectionStyle = .none

        thumb.contentMode = .scaleAspectFit
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 8
        thumb.backgroundColor = UIColor(red: 0.10, green: 0.12, blue: 0.15, alpha: 1)

        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 16, weight: .medium)
        titleLabel.numberOfLines = 3

        descLabel.textColor = UIColor(red: 0.60, green: 0.64, blue: 0.68, alpha: 1)
        descLabel.font = .systemFont(ofSize: 13)
        descLabel.numberOfLines = 1

        metaLabel.textColor = UIColor(red: 0.40, green: 0.44, blue: 0.49, alpha: 1)
        metaLabel.font = .systemFont(ofSize: 12)

        col.axis = .vertical
        col.spacing = 4
        col.alignment = .fill
        col.addArrangedSubview(titleLabel)
        col.addArrangedSubview(descLabel)
        col.addArrangedSubview(metaLabel)

        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 10
        row.addArrangedSubview(thumb)
        row.addArrangedSubview(col)
        contentView.addSubview(row)

        row.translatesAutoresizingMaskIntoConstraints = false
        thumb.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
            thumb.widthAnchor.constraint(equalToConstant: 118)
        ])
        ratioConstraint = thumb.heightAnchor.constraint(equalTo: thumb.widthAnchor,
                                                        multiplier: ratio)
        ratioConstraint?.isActive = true
    }

    required init?(coder: NSCoder) { fatalError() }

    func fill(_ item: ONEItem) {
        titleLabel.text = item.title
        let d = item.desc
        descLabel.text = d
        descLabel.isHidden = (d.isEmpty || d == item.title)
        metaLabel.text = item.meta
        thumb.image = nil
        thumbPath = item.thumb
        setRatio(0.75, notify: false)
        if item.thumb.isEmpty { return }
        let path = item.thumb
        ONEImageLoader.shared.load(path) { [weak self] img in
            guard let self = self, self.thumbPath == path, let img = img,
                  img.size.width > 0 else { return }
            self.thumb.image = img
            let r = max(0.6, min(1.6, img.size.height / img.size.width))
            self.setRatio(r, notify: true)
        }
    }

    private func setRatio(_ r: CGFloat, notify: Bool) {
        if abs(r - ratio) < 0.01 { return }
        ratio = r
        ratioConstraint?.isActive = false
        ratioConstraint = thumb.heightAnchor.constraint(equalTo: thumb.widthAnchor, multiplier: r)
        ratioConstraint?.isActive = true
        if notify { onHeightChange?() }
    }
}

final class ListController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate {
    private let table = UITableView()
    private let statusLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var rows: [ListRow] = []
    private var page = 0
    private var loading = false
    private var noMore = false
    private var cat: ONECat
    private var started = false
    private var lastShownDate = ""
    private var keyword = ""

    init(cat: ONECat) {
        self.cat = cat
        super.init(nibName: nil, bundle: nil)
        self.title = cat.name
    }

    required init?(coder: NSCoder) { fatalError() }

    private var isHome: Bool {
        if case .day = cat.kind { return true }
        return false
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        table.backgroundColor = .black
        table.dataSource = self
        table.delegate = self
        table.register(HomeCardCell.self, forCellReuseIdentifier: "home")
        table.register(DateHeaderCell.self, forCellReuseIdentifier: "date")
        table.register(ItemCell.self, forCellReuseIdentifier: "cell")
        table.rowHeight = UITableView.automaticDimension
        table.estimatedRowHeight = 260
        table.separatorStyle = .none
        table.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 20, right: 0)
        view.addSubview(table)
        table.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let rc = UIRefreshControl()
        rc.tintColor = .lightGray
        rc.addTarget(self, action: #selector(onRefresh), for: .valueChanged)
        table.refreshControl = rc

        statusLabel.textColor = UIColor(white: 0.68, alpha: 1)
        statusLabel.font = .systemFont(ofSize: 16)
        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center
        statusLabel.isUserInteractionEnabled = true
        statusLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(onTapStatus)))
        view.addSubview(statusLabel)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            statusLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])

        spinner.color = .lightGray
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40)
        ])
        showStatus("正在加载…")
        NotificationCenter.default.addObserver(self,
            selector: #selector(onForeground),
            name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    @objc private func onForeground() {
        if rows.isEmpty && !loading {
            noMore = false
            loadNext()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !started {
            started = true
            loadNext()
        } else if rows.isEmpty && !loading {
            noMore = false
            loadNext()
        }
    }

    func setCat(_ c: ONECat) {
        cat = c
        keyword = ""
        title = c.name
        rows.removeAll()
        lastShownDate = ""
        page = 0
        noMore = false
        loading = false
        started = true
        table.reloadData()
        showStatus("正在加载…")
        loadNext()
    }

    /// 搜索模式：结果用同一套列表展示；keyword 为空则回到分类。
    func setSearch(_ kw: String) {
        keyword = kw
        rows.removeAll()
        lastShownDate = ""
        page = 0
        noMore = false
        loading = false
        started = true
        table.reloadData()
        showStatus(kw.isEmpty ? "正在加载…" : "正在搜索…")
        loadNext(force: true)
    }

    private func showStatus(_ text: String?) {
        statusLabel.isHidden = (text == nil)
        statusLabel.text = text
    }

    private func appendItems(_ got: [ONEItem]) {
        if isHome {
            for it in got {
                let d = String(it.date.prefix(10))
                if !d.isEmpty && d != lastShownDate {
                    rows.append(.date(d))
                    lastShownDate = d
                }
                rows.append(.item(it))
            }
        } else {
            rows.append(contentsOf: got.map { .item($0) })
        }
    }

    func loadNext(force: Bool = false) {
        if loading || noMore { return }
        loading = true
        let p = page + 1
        let theCat = cat
        let kw = keyword
        if rows.isEmpty {
            showStatus(nil)
            spinner.startAnimating()
        }
        DispatchQueue.global(qos: .userInitiated).async {
            ONEApi.shared.bootstrap(force: force)
            var got: [ONEItem] = []
            if ONEApi.shared.lastError.isEmpty {
                if kw.isEmpty {
                    got = ONEApi.shared.pageItems(cat: theCat, page: p)
                } else {
                    got = ONEApi.shared.search(kw, page: p)
                }
            }
            let err = ONEApi.shared.lastError
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.cat.id == theCat.id,
                      self.keyword == kw else { return }
                self.loading = false
                self.spinner.stopAnimating()
                self.table.refreshControl?.endRefreshing()
                if !got.isEmpty {
                    self.page = p
                    self.appendItems(got)
                    self.showStatus(nil)
                    self.table.reloadData()
                    return
                }
                self.noMore = true
                if self.rows.isEmpty {
                    if !err.isEmpty {
                        self.showStatus("加载失败\n" + err + "\n\n点这里重试")
                    } else {
                        self.showStatus("没有内容\n\n点这里重试，或下拉刷新")
                    }
                }
            }
        }
    }

    @objc private func onTapStatus() {
        if loading { return }
        page = 0
        noMore = false
        rows.removeAll()
        lastShownDate = ""
        table.reloadData()
        loadNext(force: true)
    }

    @objc private func onRefresh() {
        if loading {
            table.refreshControl?.endRefreshing()
            return
        }
        page = 0
        noMore = false
        rows.removeAll()
        lastShownDate = ""
        table.reloadData()
        loadNext(force: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return rows.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch rows[indexPath.row] {
        case .date(let d):
            let cell = tableView.dequeueReusableCell(withIdentifier: "date", for: indexPath) as! DateHeaderCell
            cell.fill(d)
            return cell
        case .item(let it):
            if isHome {
                let cell = tableView.dequeueReusableCell(withIdentifier: "home", for: indexPath) as! HomeCardCell
                cell.onHeightChange = { [weak self] in
                    guard let self = self else { return }
                    self.table.beginUpdates()
                    self.table.endUpdates()
                }
                cell.fill(it)
                return cell
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath) as! ItemCell
            cell.onHeightChange = { [weak self] in
                guard let self = self else { return }
                self.table.beginUpdates()
                self.table.endUpdates()
            }
            cell.fill(it)
            return cell
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if case .item(let it) = rows[indexPath.row] {
            openItem(it)
        }
    }

    private func openItem(_ it: ONEItem) {
        // 演员条目：有 main_name / 无 model_id 时当作演员，展示其作品
        let looksActor = it.raw["main_name"] != nil && it.modelId == 0
        if looksActor {
            let vc = ActorController(actor: it)
            navigationController?.pushViewController(vc, animated: true)
            return
        }
        let d = DetailController(item: it)
        navigationController?.pushViewController(d, animated: true)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let y = scrollView.contentOffset.y
        let h = scrollView.contentSize.height - scrollView.bounds.height
        if y > h - 400 { loadNext() }
    }
}

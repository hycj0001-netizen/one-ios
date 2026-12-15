import UIKit

final class ItemCell: UITableViewCell {
    private let thumb = UIImageView()
    private let titleLabel = UILabel()
    private let metaLabel = UILabel()
    private var thumbPath = ""

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .black
        contentView.backgroundColor = .black
        selectionStyle = .none

        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 12
        thumb.backgroundColor = UIColor(white: 0.1, alpha: 1)
        contentView.addSubview(thumb)

        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 14)
        titleLabel.numberOfLines = 3
        titleLabel.lineBreakMode = .byTruncatingTail
        contentView.addSubview(titleLabel)

        metaLabel.textColor = UIColor(white: 0.45, alpha: 1)
        metaLabel.font = .systemFont(ofSize: 10)
        contentView.addSubview(metaLabel)

        thumb.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            thumb.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            thumb.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            thumb.widthAnchor.constraint(equalToConstant: 100),
            thumb.heightAnchor.constraint(equalToConstant: 100),
            thumb.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -10),

            titleLabel.leadingAnchor.constraint(equalTo: thumb.trailingAnchor, constant: 10),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),

            metaLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            metaLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            metaLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            metaLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -8)
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func fill(_ item: ONEItem) {
        titleLabel.text = item.title
        metaLabel.text = item.meta
        thumbPath = item.thumb
        thumb.image = nil
        if item.thumb.isEmpty { return }
        let path = item.thumb
        ONEImageLoader.shared.load(path) { [weak self] img in
            guard let self = self, self.thumbPath == path else { return }
            self.thumb.image = img
        }
    }
}

final class ListController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate {
    private let table = UITableView()
    private var items: [ONEItem] = []
    private var page = 0
    private var loading = false
    private var noMore = false
    private var cat: ONECat
    private var started = false

    init(cat: ONECat) {
        self.cat = cat
        super.init(nibName: nil, bundle: nil)
        self.title = cat.name
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        table.backgroundColor = .black
        table.dataSource = self
        table.delegate = self
        table.register(ItemCell.self, forCellReuseIdentifier: "cell")
        table.rowHeight = 120
        table.separatorStyle = .none
        view.addSubview(table)
        table.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !started {
            started = true
            loadNext()
        }
    }

    func setCat(_ c: ONECat) {
        cat = c
        title = c.name
        items.removeAll()
        page = 0
        noMore = false
        loading = false
        started = true
        table.reloadData()
        loadNext()
    }

    func loadNext() {
        if loading || noMore { return }
        loading = true
        let p = page + 1
        let theCat = cat
        DispatchQueue.global(qos: .userInitiated).async {
            ONEApi.shared.bootstrap()
            let got = ONEApi.shared.pageItems(cat: theCat, page: p)
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.cat.id == theCat.id else { return }
                self.loading = false
                if got.isEmpty {
                    self.noMore = true
                } else {
                    self.page = p
                    self.items.append(contentsOf: got)
                    self.table.reloadData()
                }
            }
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell") as! ItemCell
        cell.fill(items[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let it = items[indexPath.row]
        openItem(it)
    }

    private func openItem(_ it: ONEItem) {
        // 演员条目：有 main_name / 无 model_id 时当作演员，展示其作品
        let looksActor = it.raw["main_name"] != nil && it.modelId == 0
        if looksActor {
            let c = ONECat("actor_\(it.id)", it.title, .actorWorks(it.id))
            let vc = ListController(cat: c)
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

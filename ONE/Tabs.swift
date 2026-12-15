import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        UINavigationBar.appearance().barStyle = .black
        UINavigationBar.appearance().tintColor = .white
        UINavigationBar.appearance().titleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: UIFont.boldSystemFont(ofSize: 20)
        ]
        UITabBarItem.appearance().setTitleTextAttributes(
            [.font: UIFont.systemFont(ofSize: 13, weight: .medium)], for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes(
            [.font: UIFont.systemFont(ofSize: 13, weight: .semibold)], for: .selected)
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.white], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.black], for: .selected)
        UISegmentedControl.appearance().selectedSegmentTintColor = .white

        let w = UIWindow(frame: UIScreen.main.bounds)
        w.overrideUserInterfaceStyle = .dark
        w.backgroundColor = .black
        w.rootViewController = MainTabController()
        w.makeKeyAndVisible()
        window = w
        DispatchQueue.global(qos: .userInitiated).async {
            ONEApi.shared.bootstrap()
        }
        return true
    }
}

final class MainTabController: UITabBarController {
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        tabBar.barStyle = .black
        tabBar.tintColor = .white

        let home = ListController(cat: ONECat("day", "首页", .day))
        home.title = "首页"
        home.tabBarItem.title = "首页"

        let find = FindController()
        find.title = "发现"
        find.tabBarItem.title = "发现"

        let vod = VodController()
        vod.title = "点播"
        vod.tabBarItem.title = "点播"

        let fav = FavController()
        fav.title = "收藏"
        fav.tabBarItem.title = "收藏"

        let me = MeController()
        me.title = "我的"
        me.tabBarItem.title = "我的"

        home.tabBarItem.image = UIImage(systemName: "house")
        find.tabBarItem.image = UIImage(systemName: "magnifyingglass")
        vod.tabBarItem.image = UIImage(systemName: "play.rectangle")
        fav.tabBarItem.image = UIImage(systemName: "heart")
        me.tabBarItem.image = UIImage(systemName: "person")

        viewControllers = [home, find, vod, fav, me].map { UINavigationController(rootViewController: $0) }
        UINavigationBar.appearance().barStyle = .black
        UINavigationBar.appearance().tintColor = .white
        UINavigationBar.appearance().titleTextAttributes = [.foregroundColor: UIColor.white]
    }
}

// MARK: - 发现：内容 / 演员

final class FindController: UIViewController {
    private let modeSeg = UISegmentedControl(items: ["内容", "演员"])
    private let subSeg = UISegmentedControl()
    private let content = ListController(cat: ONECat("find", "发现", .discovery(model: 1, tag: 0, sort: "published_at")))

    private let contentKinds: [(Int, String)] = ONEConst.models.filter { $0.0 != 6 }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        addChild(content)
        view.addSubview(content.view)
        content.view.translatesAutoresizingMaskIntoConstraints = false

        modeSeg.selectedSegmentIndex = 0

        view.addSubview(modeSeg)
        view.addSubview(subSeg)
        modeSeg.translatesAutoresizingMaskIntoConstraints = false
        subSeg.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            modeSeg.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            modeSeg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            modeSeg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            subSeg.topAnchor.constraint(equalTo: modeSeg.bottomAnchor, constant: 6),
            subSeg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            subSeg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            content.view.topAnchor.constraint(equalTo: subSeg.bottomAnchor, constant: 6),
            content.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            content.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        modeSeg.addTarget(self, action: #selector(modeChanged), for: .valueChanged)
        subSeg.addTarget(self, action: #selector(subChanged), for: .valueChanged)
        fillSub()
    }

    private func fillSub() {
        subSeg.removeAllSegments()
        if modeSeg.selectedSegmentIndex == 0 {
            for (i, m) in contentKinds.enumerated() {
                subSeg.insertSegment(withTitle: m.1, at: i, animated: false)
            }
            subSeg.selectedSegmentIndex = 0
            content.setCat(ONECat("find_\(contentKinds[0].0)", contentKinds[0].1,
                                  .discovery(model: contentKinds[0].0, tag: 0, sort: "published_at")))
        } else {
            for (i, n) in ONEConst.navs.enumerated() {
                subSeg.insertSegment(withTitle: n.1, at: i, animated: false)
            }
            subSeg.selectedSegmentIndex = 0
            content.setCat(ONECat("nav_\(ONEConst.navs[0].0)", "演员·\(ONEConst.navs[0].1)",
                                  .actors(nav: ONEConst.navs[0].0)))
        }
    }

    @objc private func modeChanged() {
        fillSub()
    }

    @objc private func subChanged() {
        let i = subSeg.selectedSegmentIndex
        if modeSeg.selectedSegmentIndex == 0 {
            guard i >= 0, i < contentKinds.count else { return }
            let m = contentKinds[i]
            content.setCat(ONECat("find_\(m.0)", m.1,
                                  .discovery(model: m.0, tag: 0, sort: "published_at")))
        } else {
            guard i >= 0, i < ONEConst.navs.count else { return }
            let n = ONEConst.navs[i]
            content.setCat(ONECat("nav_\(n.0)", "演员·\(n.1)", .actors(nav: n.0)))
        }
    }
}

// MARK: - 点播：搜索 + 标签胶囊 + 排序

final class VodController: UIViewController, UITextFieldDelegate {
    private let search = UITextField()
    private let chipScroll = UIScrollView()
    private let chipStack = UIStackView()
    private var chips: [UIButton] = []
    private let sortBar = UIStackView()
    private let byDate = UIButton(type: .system)
    private let byHot = UIButton(type: .system)
    private let content = ListController(cat: ONECat("vod", "点播", .discovery(model: 6, tag: 0, sort: "published_at")))
    private let tagList: [(Int, String)] = [(0, "全部")] + ONEConst.tags
    private var curTag = 0
    private var curSort = "published_at"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        addChild(content)
        view.addSubview(content.view)

        search.textColor = .white
        search.font = .systemFont(ofSize: 16)
        search.backgroundColor = UIColor(white: 0.12, alpha: 1)
        search.layer.cornerRadius = 10
        search.clipsToBounds = true
        search.returnKeyType = .search
        search.clearButtonMode = .whileEditing
        search.attributedPlaceholder = NSAttributedString(
            string: "片名、关键词…",
            attributes: [.foregroundColor: UIColor(red: 0.47, green: 0.50, blue: 0.55, alpha: 1)])
        search.delegate = self
        search.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 40))
        search.leftViewMode = .always
        view.addSubview(search)

        chipScroll.showsHorizontalScrollIndicator = false
        chipScroll.alwaysBounceHorizontal = true
        chipStack.axis = .horizontal
        chipStack.spacing = 8
        chipStack.alignment = .center
        chipScroll.addSubview(chipStack)
        view.addSubview(chipScroll)
        buildChips()

        byDate.setTitle("按发布时间", for: .normal)
        byHot.setTitle("按最受欢迎", for: .normal)
        for b in [byDate, byHot] {
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        }
        byDate.addTarget(self, action: #selector(tapDate), for: .touchUpInside)
        byHot.addTarget(self, action: #selector(tapHot), for: .touchUpInside)
        sortBar.axis = .horizontal
        sortBar.distribution = .fillEqually
        sortBar.addArrangedSubview(byDate)
        sortBar.addArrangedSubview(byHot)
        view.addSubview(sortBar)

        content.view.translatesAutoresizingMaskIntoConstraints = false
        search.translatesAutoresizingMaskIntoConstraints = false
        chipScroll.translatesAutoresizingMaskIntoConstraints = false
        chipStack.translatesAutoresizingMaskIntoConstraints = false
        sortBar.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            search.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            search.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            search.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            search.heightAnchor.constraint(equalToConstant: 40),

            chipScroll.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 8),
            chipScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            chipScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            chipScroll.heightAnchor.constraint(equalToConstant: 42),

            chipStack.topAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.topAnchor),
            chipStack.bottomAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.bottomAnchor),
            chipStack.leadingAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.leadingAnchor, constant: 12),
            chipStack.trailingAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.trailingAnchor, constant: -12),
            chipStack.heightAnchor.constraint(equalTo: chipScroll.frameLayoutGuide.heightAnchor),

            sortBar.topAnchor.constraint(equalTo: chipScroll.bottomAnchor, constant: 2),
            sortBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            sortBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            sortBar.heightAnchor.constraint(equalToConstant: 38),

            content.view.topAnchor.constraint(equalTo: sortBar.bottomAnchor, constant: 2),
            content.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            content.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        paintChips()
        paintSort()
    }

    private func buildChips() {
        for (i, t) in tagList.enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t.1, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            b.contentEdgeInsets = UIEdgeInsets(top: 7, left: 16, bottom: 7, right: 16)
            b.layer.cornerRadius = 17
            b.tag = i
            b.addTarget(self, action: #selector(tapChip(_:)), for: .touchUpInside)
            chips.append(b)
            chipStack.addArrangedSubview(b)
        }
    }

    private func paintChips() {
        for (i, b) in chips.enumerated() {
            let on = tagList[i].0 == curTag
            b.backgroundColor = on ? UIColor(red: 0.18, green: 0.49, blue: 1.0, alpha: 1)
                                   : UIColor(white: 0.14, alpha: 1)
            b.setTitleColor(on ? .white : UIColor(red: 0.60, green: 0.64, blue: 0.68, alpha: 1),
                            for: .normal)
        }
    }

    private func paintSort() {
        let d = (curSort == "published_at")
        let blue = UIColor(red: 0.18, green: 0.49, blue: 1.0, alpha: 1)
        let gray = UIColor(red: 0.55, green: 0.60, blue: 0.66, alpha: 1)
        byDate.setTitleColor(d ? blue : gray, for: .normal)
        byHot.setTitleColor(d ? gray : blue, for: .normal)
    }

    @objc private func tapChip(_ sender: UIButton) {
        let i = sender.tag
        guard i >= 0, i < tagList.count else { return }
        curTag = tagList[i].0
        paintChips()
        reload()
    }

    @objc private func tapDate() {
        if curSort == "published_at" { return }
        curSort = "published_at"
        paintSort()
        reload()
    }

    @objc private func tapHot() {
        if curSort == "like_number" { return }
        curSort = "like_number"
        paintSort()
        reload()
    }

    private func reload() {
        search.text = ""
        content.setCat(ONECat("vod_\(curTag)_\(curSort)", "点播",
                              .discovery(model: 6, tag: curTag, sort: curSort)))
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        let kw = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if kw.isEmpty {
            reload()
        } else {
            content.setSearch(kw)
        }
        return true
    }

    func textFieldShouldClear(_ textField: UITextField) -> Bool {
        DispatchQueue.main.async { self.reload() }
        return true
    }
}

// MARK: - 收藏

final class FavController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let table = UITableView()
    private var items: [ONEItem] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        table.backgroundColor = .black
        table.dataSource = self
        table.delegate = self
        table.register(ItemCell.self, forCellReuseIdentifier: "cell")
        table.rowHeight = 134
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
        items = ONEStore.favorites()
        table.reloadData()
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
        let d = DetailController(item: items[indexPath.row])
        navigationController?.pushViewController(d, animated: true)
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle,
                   forRowAt indexPath: IndexPath) {
        if editingStyle == .delete {
            ONEStore.remove(items[indexPath.row].id)
            items.remove(at: indexPath.row)
            tableView.deleteRows(at: [indexPath], with: .automatic)
        }
    }
}

// MARK: - 我的

final class MeController: UIViewController {
    private let label = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        label.textColor = .white
        label.numberOfLines = 0
        label.font = .systemFont(ofSize: 16)
        label.textAlignment = .left
        view.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])
        refresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    private func refresh() {
        let s = ONESession.load()
        var lines: [String] = []
        lines.append("ONE 客户端（iOS）")
        lines.append("")
        lines.append("登录状态：" + (s.token.isEmpty ? "游客" : "已登录"))
        if !s.nick.isEmpty { lines.append("昵称：" + s.nick) }
        lines.append("")
        lines.append("协议版本：app-version \(ONEConst.appVersion)")
        lines.append("接口中心：" + (ONEApi.shared.host.isEmpty ? "未连接" : ONEApi.shared.host))
        lines.append("初始化：" + (ONEApi.shared.isBooted ? "已就绪" : "未完成"))
        if !ONEApi.shared.lastError.isEmpty {
            lines.append("最后错误：" + ONEApi.shared.lastError)
        }
        lines.append("")
        lines.append("首页 / 发现 / 点播 / 收藏")
        lines.append("详情页点视频可播放完整直链；播放器里可切字幕、倍速、显示模式、全屏。")
        label.text = lines.joined(separator: "\n")
    }
}

// MARK: - 收藏存储

enum ONEStore {
    static let favKey = "one_favorites"

    static func favorites() -> [ONEItem] {
        guard let data = UserDefaults.standard.data(forKey: favKey),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return arr.compactMap { ONEItem($0) }
    }

    static func isFav(_ id: String) -> Bool {
        return favorites().contains { $0.id == id }
    }

    static func toggle(_ item: ONEItem) {
        var arr = favorites()
        if let i = arr.firstIndex(where: { $0.id == item.id }) {
            arr.remove(at: i)
        } else {
            arr.insert(item, at: 0)
        }
        let raw = arr.map { it -> [String: Any] in
            return ["id": it.id, "title": it.title, "thumb": it.thumb,
                    "model_id": it.modelId, "published_at": it.date,
                    "like_number": it.like, "author": it.author]
        }
        if let data = try? JSONSerialization.data(withJSONObject: raw) {
            UserDefaults.standard.set(data, forKey: favKey)
        }
    }

    static func remove(_ id: String) {
        var arr = favorites()
        arr.removeAll { $0.id == id }
        let raw = arr.map { it -> [String: Any] in
            return ["id": it.id, "title": it.title, "thumb": it.thumb,
                    "model_id": it.modelId, "published_at": it.date,
                    "like_number": it.like, "author": it.author]
        }
        if let data = try? JSONSerialization.data(withJSONObject: raw) {
            UserDefaults.standard.set(data, forKey: favKey)
        }
    }
}

import UIKit

/// 字幕面板：搜索 / 贴链接 / 样式 / 偏移。
enum SubtitleUI {

    static func present(_ vc: UIViewController, player: ONEPlayerView) {
        let cur = player.subtitleTrack
        let status = (cur == nil || cur!.isEmpty)
            ? "当前未加载字幕"
            : "\(cur!.source.isEmpty ? "已加载" : cur!.source) · \(cur!.format) · \(cur!.cues.count) 条"

        let sheet = UIAlertController(title: "字幕", message: status, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "在线搜索（按片名）", style: .default) { _ in
            searchByTitle(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "手动输入关键词搜索", style: .default) { _ in
            inputKeyword(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "输入字幕链接（.srt / .ass / .vtt）", style: .default) { _ in
            inputURL(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "字号 \(Int(player.subtitleSizeValue))sp", style: .default) { _ in
            sizeMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "位置", style: .default) { _ in
            anchorMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "样式（描边/底色）", style: .default) { _ in
            styleMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "时间偏移", style: .default) { _ in
            offsetMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "关闭字幕", style: .destructive) { _ in
            player.setSubtitle(nil)
        })
        sheet.addAction(UIAlertAction(title: "收起", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = vc.view
            pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY,
                                    width: 0, height: 0)
        }
        vc.present(sheet, animated: true)
    }

    private static func searchByTitle(_ vc: UIViewController, player: ONEPlayerView) {
        let kw = player.titleText.isEmpty ? "" : player.titleText
        if kw.isEmpty {
            inputKeyword(vc, player: player)
            return
        }
        doSearch(vc, player: player, keyword: kw)
    }

    private static func inputKeyword(_ vc: UIViewController, player: ONEPlayerView) {
        let alert = UIAlertController(title: "输入搜索关键词", message: "片名 / 番号，例如 TPPN-239",
                                      preferredStyle: .alert)
        alert.addTextField { tf in
            tf.textColor = .white
            tf.placeholder = "关键词"
        }
        alert.addAction(UIAlertAction(title: "搜索", style: .default) { _ in
            let kw = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespaces) ?? ""
            if kw.isEmpty { return }
            doSearch(vc, player: player, keyword: kw)
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        vc.present(alert, animated: true)
    }

    private static func doSearch(_ vc: UIViewController, player: ONEPlayerView, keyword: String) {
        let loading = UIAlertController(title: nil, message: "正在搜索「\(keyword)」…",
                                        preferredStyle: .alert)
        vc.present(loading, animated: false)
        DispatchQueue.global(qos: .userInitiated).async {
            let hits = ONESubtitles.search(keyword, limit: 20)
            DispatchQueue.main.async {
                loading.dismiss(animated: false) {
                    if hits.isEmpty {
                        let e = UIAlertController(title: "没搜到",
                                                  message: "换个关键词，或直接贴字幕链接",
                                                  preferredStyle: .alert)
                        e.addAction(UIAlertAction(title: "好", style: .default))
                        vc.present(e, animated: true)
                        return
                    }
                    pick(vc, player: player, keyword: keyword, hits: hits)
                }
            }
        }
    }

    private static func pick(_ vc: UIViewController, player: ONEPlayerView,
                             keyword: String, hits: [ONESubtitles.Hit]) {
        let sheet = UIAlertController(title: "「\(keyword)」找到 \(hits.count) 条",
                                      message: nil, preferredStyle: .actionSheet)
        for h in hits {
            sheet.addAction(UIAlertAction(title: h.name + "  [" + h.format + "]", style: .default) { _ in
                load(vc, player: player, url: h.url)
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        vc.present(sheet, animated: true)
    }

    private static func load(_ vc: UIViewController, player: ONEPlayerView, url: String) {
        let loading = UIAlertController(title: nil, message: "正在下载字幕…", preferredStyle: .alert)
        vc.present(loading, animated: false)
        DispatchQueue.global(qos: .userInitiated).async {
            let t = ONESubtitles.fromURL(url, name: url)
            DispatchQueue.main.async {
                loading.dismiss(animated: false) {
                    if let t = t, !t.isEmpty {
                        player.setSubtitle(t)
                    } else {
                        let e = UIAlertController(title: "字幕解析失败",
                                                  message: "换个来源试试", preferredStyle: .alert)
                        e.addAction(UIAlertAction(title: "好", style: .default))
                        vc.present(e, animated: true)
                    }
                }
            }
        }
    }

    private static func inputURL(_ vc: UIViewController, player: ONEPlayerView) {
        let alert = UIAlertController(title: "字幕链接", message: nil, preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "https://.../movie.srt"
            tf.textColor = .white
        }
        alert.addAction(UIAlertAction(title: "载入", style: .default) { _ in
            let u = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespaces) ?? ""
            if u.isEmpty { return }
            load(vc, player: player, url: u)
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        vc.present(alert, animated: true)
    }

    private static func sizeMenu(_ vc: UIViewController, player: ONEPlayerView) {
        let sheet = UIAlertController(title: "字号", message: "当前 \(Int(player.subtitleSizeValue))sp",
                                      preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "A-（-2sp）", style: .default) { _ in
            player.setSubtitleStyle(size: max(8, player.subtitleSizeValue - 2)); sizeMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "A+（+2sp）", style: .default) { _ in
            player.setSubtitleStyle(size: min(40, player.subtitleSizeValue + 2)); sizeMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "完成", style: .cancel))
        vc.present(sheet, animated: true)
    }

    private static func anchorMenu(_ vc: UIViewController, player: ONEPlayerView) {
        let sheet = UIAlertController(title: "位置", message: nil, preferredStyle: .actionSheet)
        for (i, name) in ["顶部", "居中", "底部"].enumerated() {
            sheet.addAction(UIAlertAction(title: name, style: .default) { _ in
                player.setSubtitleStyle(anchor: i)
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        vc.present(sheet, animated: true)
    }

    private static func styleMenu(_ vc: UIViewController, player: ONEPlayerView) {
        let sheet = UIAlertController(title: "样式", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "描边 " + (player.subtitleOutlineValue ? "关" : "开"),
                                      style: .default) { _ in
            player.setSubtitleStyle(outline: !player.subtitleOutlineValue)
        })
        sheet.addAction(UIAlertAction(title: "底色 " + (player.subtitleBackgroundValue ? "关" : "开"),
                                      style: .default) { _ in
            player.setSubtitleStyle(background: !player.subtitleBackgroundValue)
        })
        sheet.addAction(UIAlertAction(title: "完成", style: .cancel))
        vc.present(sheet, animated: true)
    }

    private static func offsetMenu(_ vc: UIViewController, player: ONEPlayerView) {
        let sheet = UIAlertController(title: "时间偏移",
                                      message: "当前 \(Double(player.subtitleOffset) / 1000.0)s",
                                      preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "-0.5s", style: .default) { _ in
            player.setSubtitleOffset(player.subtitleOffset - 500); offsetMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "+0.5s", style: .default) { _ in
            player.setSubtitleOffset(player.subtitleOffset + 500); offsetMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "归零", style: .default) { _ in
            player.setSubtitleOffset(0); offsetMenu(vc, player: player)
        })
        sheet.addAction(UIAlertAction(title: "完成", style: .cancel))
        vc.present(sheet, animated: true)
    }
}

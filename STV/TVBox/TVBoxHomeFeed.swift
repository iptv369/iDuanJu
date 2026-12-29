import SwiftUI

/// 首页里的 TVBox 站点页：把 1.0.33 的 TVBox 引擎站点直接铺到首页，作为顶部「换源」栏的站点页。
/// 顶部分类使用站点自己的分类，点卡片进入原生详情页与播放器。
struct TVBoxHomeFeed: View {
    let source: DramaSource
    var isPrimary: Bool = false
    @ObservedObject private var store = TVBoxStore.shared
    @ObservedObject private var gate = SourceGate.shared
    @StateObject private var hub = TVBoxHubModel()

    var body: some View {
        let uid = source.tvboxUID ?? ""
        if let repo = store.activeRepo, !uid.isEmpty {
            if let site = store.visibleSites(repo, adult: gate.unlocked).first(where: { $0.uid == uid }) {
                let stamp = TVBoxStore.stamp(repo)
                TVBoxHomePane(pane: hub.site(uid, stamp), hub: hub, stamp: stamp)
                    .id(site.uid)
            } else {
                empty("站点未启用", "到「片源管理 → TVBox 配置」里重新启用这个站点。")
            }
        } else {
            empty("还没有 TVBox 站点", "到「片源管理 → TVBox 配置」导入站点配置。")
        }
    }

    private func empty(_ title: String, _ message: String) -> some View {
        ScrollView {
            DSEmptyState(title, systemImage: "tv", message: message)
                .padding(.top, 60)
        }
        .scrollIndicators(.hidden)
        .homePageInset()
    }
}

private struct TVBoxHomePane: View {
    @ObservedObject var pane: SitePane
    let hub: TVBoxHubModel
    let stamp: String
    @Environment(\.layoutMetrics) private var layout

    var body: some View {
        VStack(spacing: 0) {
            if pane.tabs.count > 1 {
                ChipRow(
                    items: pane.tabs,
                    selection: Binding(
                        get: { pane.tab },
                        set: { next in if pane.category != next.id { pane.category = next.id } }
                    ),
                    label: { $0.name },
                    leading: layout.pagePadding,
                    idPrefix: "home.tvbox.category"
                )
                .frame(height: 38)
            }
            if let folder = pane.folders.last {
                TVBoxHomeFeedList(pane: pane, key: FeedKey(tid: folder.vodId), hub: hub)
            } else if pane.category.isEmpty {
                VodGrid(
                    cells: pane.cells,
                    loading: pane.loading && pane.cells.isEmpty,
                    error: pane.error,
                    empty: "这个站点没有推荐内容",
                    hub: hub,
                    retry: { pane.refresh() }
                ) { Color.clear.frame(height: 1) }
                .refreshable { await pane.reload() }
            } else {
                TVBoxHomeFeedList(
                    pane: pane,
                    key: FeedKey(tid: pane.category, extend: pane.picked(pane.category)),
                    hub: hub
                )
            }
        }
        .homePageInset()
        .task(id: stamp + "|" + pane.uid) { pane.ensure() }
    }
}

private struct TVBoxHomeFeedList: View {
    @ObservedObject var pane: SitePane
    let key: FeedKey
    let hub: TVBoxHubModel

    var body: some View {
        TVBoxHomeGrid(feed: pane.feed(key), hub: hub)
    }
}

private struct TVBoxHomeGrid: View {
    @ObservedObject var feed: VodFeed
    let hub: TVBoxHubModel

    var body: some View {
        VodGrid(
            cells: feed.cells,
            loading: feed.loading,
            error: feed.error,
            empty: "这里还没有内容",
            hub: hub,
            more: { feed.more() },
            retry: { feed.retry() }
        ) { EmptyView() }
        .refreshable { await feed.reload() }
        .task { feed.ensure() }
    }
}

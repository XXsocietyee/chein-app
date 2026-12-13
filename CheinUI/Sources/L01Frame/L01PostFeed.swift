import CheinDesign
import Combine
import SwiftUI

struct PostFeedPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            L01Scroll {
                VStack(alignment: .leading, spacing: 0) {
                    L01RootChrome(title: CheinCopy(zh: "帖文", en: "Posts")) {
                        L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                    }
                    if state == "signed-out" {
                        L01SignedOut(detail: CheinCopy(zh: "登录后查看和发布帖文", en: "Sign in to view and publish posts"))
                    } else {
                        compose
                        if state == "loading" {
                            L01Skeleton().padding(.top, CheinSpace.side)
                        } else if state == "empty" {
                            L01Empty(
                                title: CheinCopy(zh: "还没有帖文", en: "No posts yet"),
                                detail: CheinCopy(zh: "关注一些玩家，或者发第一条，分享你在城市里的发现", en: "Follow some players, or post the first one to share what you've found in the city"),
                                actionTitle: CheinCopy(zh: "发帖", en: "Post")
                            ) { session.open("post-compose") }
                        } else {
                            if state == "refreshing" {
                                ProgressView()
                                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            }
                            ForEach(Array(L01Fixtures.feed.enumerated()), id: \.element.id) { index, card in
                                L01ThreadCard(card: card)
                                if index == 1 { recs }
                            }
                        }
                    }
                }
            }
            if state != "signed-out" {
                L01Hold(hold: L01Time.fanHold, make: { session.fabMenu() }) {
                    Button { session.consumeTap { session.open("post-compose") } } label: {
                        Image(systemName: "plus")
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Circle())
                    }
                    .buttonStyle(L01PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "发帖", en: "Post").text(lang)))
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private var compose: some View {
        Button { session.open("post-compose") } label: {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(L01Fixtures.meName).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "有什么新鲜事？", en: "What's new?"))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "发布帖文", en: "publish your post").text(lang)))
    }

    private var recs: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01Text(CheinCopy(zh: "为你推荐", en: "For you"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(L01Fixtures.feedRecs) { person in
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L01Text(person.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            L01Text(person.bio).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                            Button {
                                session.toggleFollow(person.id)
                            } label: {
                                Text(CheinCopy(zh: "关注", en: "Follow").text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                    .padding(.horizontal, CheinSpace.side)
                                    .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            .buttonStyle(L01PressStyle())
                        }
                        .frame(width: CheinSpace.rowHeight * 4, alignment: .leading)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.vertical, CheinSpace.side)
    }

    private func postCard(_ post: L01Fixtures.Post) -> some View {
        let liked = session.liked.contains(post.id)
        let likes = post.likes + (liked ? 1 : 0)
        return L01Hold(make: { session.postHoldMenu() }) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                VStack(spacing: CheinSpace.cardGap) {
                    ZStack(alignment: .bottomTrailing) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        Button { session.toggleFollow(post.id) } label: {
                            Image(systemName: session.followed.contains(post.id) ? "checkmark" : "plus")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(session.followed.contains(post.id) ? CheinColor.textPrimary : CheinColor.primaryText)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(session.followed.contains(post.id) ? CheinColor.accent : CheinColor.primaryFill, in: Circle())
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "关注", en: "Following").text(lang)))
                    }
                    Capsule().fill(CheinColor.secondaryFill).frame(width: CheinRadius.xs / 2).frame(maxHeight: .infinity)
                    HStack(spacing: 0) {
                        Circle().fill(CheinColor.secondaryFill).frame(width: CheinRadius.m, height: CheinRadius.m)
                        Circle().fill(CheinColor.surface).frame(width: CheinRadius.m, height: CheinRadius.m).offset(x: -CheinRadius.xs)
                    }
                    .accessibilityHidden(true)
                }
                .frame(width: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                        L01Text(post.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        if post.verified {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(CheinColor.accent).accessibilityHidden(true)
                        }
                        Spacer(minLength: CheinSpace.side)
                        L01Text(post.when).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                        L01IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                            session.menu = session.postMoreMenu()
                        }
                    }
                    L01Text(post.whereText).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                    Button { session.open("post-detail") } label: {
                        L01Text(post.body).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(L01PressStyle())
                    if post.photoCount > 0 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinSpace.cardGap) {
                                ForEach(0..<post.photoCount, id: \.self) { _ in
                                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                        .fill(CheinColor.secondaryFill)
                                        .frame(width: post.photoCount > 1 ? CheinSpace.rowHeight * 3 : nil, height: CheinSpace.rowHeight * 3)
                                        .frame(maxWidth: post.photoCount > 1 ? nil : .infinity)
                                }
                            }
                        }
                        .onTapGesture(count: 2) { session.forceLike(post.id) }
                        .overlay {
                            if session.burstPost == post.id {
                                Image(systemName: "heart.fill")
                                    .font(.chein(.largeTitle))
                                    .foregroundStyle(CheinColor.sealInk)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "图片", en: "Image").text(lang)))
                    }
                    HStack(spacing: CheinSpace.cardGap) {
                        actionIcon(liked ? "heart.fill" : "heart", text: "\(likes)", tint: liked ? CheinColor.sealInk : CheinColor.textPrimary) { session.toggleLike(post.id) }
                        actionIcon("bubble.right", text: "\(post.comments)", tint: CheinColor.textPrimary) { session.open("post-detail") }
                        actionIcon("arrow.2.squarepath", text: "", tint: session.reposted.contains(post.id) ? CheinColor.success : CheinColor.textPrimary) { session.toggleRepost(post.id) }
                        actionIcon("paperplane", text: "", tint: CheinColor.textPrimary) { session.presentShare() }
                    }
                    L01Text(CheinCopy(zh: "\(post.comments) 条回复 · \(likes) 次赞", en: "\(post.comments) replies · \(likes) likes"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.side)
        }
    }

    private func actionIcon(_ symbol: String, text: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: symbol)
                if !text.isEmpty {
                    Text(text).font(.chein(.footnote)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(tint)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
    }
}

struct L01ThreadCard: View {
    let card: L01Fixtures.FeedCard
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let liked = session.liked.contains(card.id)
        L01Hold(make: { session.postHoldMenu() }) {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: CheinSpace.cardGap) {
                        L01Text(card.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        if card.verified {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(CheinColor.accent).accessibilityHidden(true)
                        }
                        if let topic = card.topic {
                            Image(systemName: "chevron.right").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            L01Text(topic).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    L01Text(card.when).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
                if let follow = card.follow, !card.mine {
                    Button { session.consumeTap { session.toggleFollow(card.id) } } label: {
                        Image(systemName: session.followed.contains(card.id) ? "checkmark" : "plus")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L01PressStyle())
                    .accessibilityLabel(Text(follow.text(lang)))
                }
                L01IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                    session.consumeTap { session.menu = session.postMoreMenu() }
                }
            }
            Button { session.consumeTap { session.open("post-detail", fromCard: true) } } label: {
                L01Text(card.body).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(L01PressStyle())
            if card.photos > 0 {
                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                    .fill(CheinColor.secondaryFill)
                    .frame(height: CheinSpace.rowHeight * 3)
                    .onTapGesture(count: 2) { session.forceLike(card.id) }
                    .accessibilityLabel(Text(CheinCopy(zh: "图片", en: "Image").text(lang)))
            }
            if let play = card.play {
                if play.host != nil {
                    Button { session.consumeTap { session.open("play-hub", fromCard: true) } } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            if let host = play.host { L01Text(host).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary) }
                            if let title = play.hostTitle { L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary) }
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L01PressStyle())
                } else {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L01Text(play.kind).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                        L01Text(play.title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        L01Text(play.sub).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(play.actions.indices, id: \.self) { i in
                                Button { session.consumeTap { session.open(play.actions[i].page, fromCard: true) } } label: {
                                    Text(play.actions[i].title.text(lang))
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(minHeight: CheinHit.minimum)
                                        .padding(.horizontal, CheinSpace.side)
                                        .background(CheinColor.secondaryFill, in: Capsule())
                                }
                                .buttonStyle(L01PressStyle())
                            }
                        }
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text(play.aria.text(lang)))
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                countButton(liked ? "heart.fill" : "heart", fmt(card.likes + (liked ? 1 : 0)), CheinCopy(zh: "赞", en: "Like"), liked ? CheinColor.sealInk : CheinColor.textPrimary) {
                    session.consumeTap { session.toggleLike(card.id) }
                }
                countButton("bubble.right", fmt(card.comments), CheinCopy(zh: "回复", en: "Reply"), CheinColor.textPrimary) {
                    session.consumeTap { session.open("post-detail", fromCard: true) }
                }
                countButton("arrow.2.squarepath", fmt(card.reposts), CheinCopy(zh: "转发", en: "Repost"), CheinColor.textPrimary) {
                    session.consumeTap { session.menu = session.threadRepostMenu() }
                }
                countButton("paperplane", fmt(card.shares), CheinCopy(zh: "分享", en: "Share"), CheinColor.textPrimary) {
                    session.consumeTap { session.presentShare() }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side)
        }
    }

    private func countButton(_ symbol: String, _ text: String, _ label: CheinCopy, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: symbol)
                if !text.isEmpty {
                    Text(text).font(.chein(.footnote)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(tint)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func fmt(_ n: Int) -> String {
        if n <= 0 { return "" }
        if n >= 10000 { return "\(n / 10000)万" }
        if n >= 1000 {
            let s = String(n)
            let split = s.index(s.endIndex, offsetBy: -3)
            return String(s[..<split]) + "," + String(s[split...])
        }
        return String(n)
    }
}



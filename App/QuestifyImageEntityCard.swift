import CheinRoute
import SwiftUI

/// Shared merchant/club/topic composition: full-bleed source artwork, a feathered
/// bottom scrim and overlaid text. No outline, copied reference image or invented badge.
struct QuestifyImageEntityCard<Details:View>:View {
    let imageSource:String?
    let title:String
    var subtitle:String?=nil
    var fallbackTitle:LocalizedStringKey="homeFeed.untitled"
    var fallbackSymbol:String="photo"
    var minimumHeight:CGFloat=340
    var progressiveBlur:ProgressiveBlurParameters?=nil
    var artworkIdentity:QuestifyProgressiveBlurIdentity?=nil
    var cachesFeedImage = false
    /// MP default cover (`MPAsset.BannerCover.*`) drawn aspect-fit when there is no artwork, instead of the glyph.
    var fallbackArtwork: Image? = nil
    /// Small line above the title inside the scrim (MP `v2-feyebrow`, e.g. 城市定向). Nil draws nothing.
    var eyebrow: LocalizedStringKey? = nil
    private let details:()->Details
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    private var scrimOpacity:Double { contrast == .increased ? 0.94 : 0.86 }

    init(imageSource:String?,title:String,subtitle:String?=nil,
         fallbackTitle:LocalizedStringKey="homeFeed.untitled",fallbackSymbol:String="photo",
         minimumHeight:CGFloat=340,progressiveBlur:ProgressiveBlurParameters?=nil,
         artworkIdentity:QuestifyProgressiveBlurIdentity?=nil,@ViewBuilder details:@escaping ()->Details) {
        self.imageSource=imageSource;self.title=title;self.subtitle=subtitle
        self.fallbackTitle=fallbackTitle;self.fallbackSymbol=fallbackSymbol
        self.minimumHeight=minimumHeight;self.details=details
        self.progressiveBlur=progressiveBlur;self.artworkIdentity=artworkIdentity
    }

    func cachingFeedImage(_ enabled: Bool = true) -> Self {
        var copy = self
        copy.cachesFeedImage = enabled
        return copy
    }

    func fallbackArtwork(_ image: Image) -> Self {
        var copy = self
        copy.fallbackArtwork = image
        return copy
    }

    func eyebrow(_ key: LocalizedStringKey?) -> Self {
        var copy = self
        copy.eyebrow = key
        return copy
    }

    var body:some View {
        VStack(alignment:.leading,spacing:0) {
            Spacer(minLength:120)
            LinearGradient(colors:[.clear,.black.opacity(scrimOpacity)],startPoint:.top,endPoint:.bottom)
                .frame(height:72).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:10) {
                if let eyebrow {
                    Text(eyebrow).font(.footnote.weight(.semibold)).lineLimit(nil)
                        .fixedSize(horizontal:false,vertical:true)
                        .foregroundStyle(CYDS.Tone.onMedia.opacity(0.85))
                }
                if title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { Text(fallbackTitle).cyText(.sheetTitle).lineLimit(nil).fixedSize(horizontal:false,vertical:true) }
                else { Text(verbatim:title).cyText(.sheetTitle).lineLimit(nil).fixedSize(horizontal:false,vertical:true) }
                if let subtitle,!subtitle.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
                    Text(verbatim:subtitle).font(.subheadline).lineLimit(nil)
                        .fixedSize(horizontal:false,vertical:true)
                        .foregroundStyle(CYDS.Tone.onMedia)
                }
                details().font(.subheadline).lineLimit(nil).fixedSize(horizontal:false,vertical:true)
            }
            .foregroundStyle(CYDS.Tone.onMedia)
            .padding(20)
            .frame(maxWidth:.infinity,alignment:.leading)
            // Opaque backing keeps text contrast independent of artwork and compositing.
            .background(.black)
            .environment(\.colorScheme,.dark)
        }
        .frame(maxWidth:.infinity,minHeight:minimumHeight,alignment:.bottomLeading)
        .background {
            GeometryReader { geometry in
                ZStack(alignment:.topTrailing) {
                    // native-r3-b: system gray instead of a hard-coded RGB placeholder.
                    Color(uiColor: .systemGray4)
                    if let url=QuestifyCardArtwork.safeURL(imageSource) {
                        if let progressiveBlur {
                            if let artworkIdentity, let origin=ObjectCardMediaPolicy.origin(url.absoluteString) {
                                // One load replaces this card's AsyncImage load. The existing safe source
                                // is the sole approved origin; the bounded loader does not follow redirects.
                                QuestifyProgressiveBlurArtwork(url:url,identity:artworkIdentity,
                                    reader:ObjectCardBoundedImageLoader(policy:.init(approvedOrigins:[origin])),
                                    parameters:progressiveBlur,placeholder:{ placeholder })
                                    .frame(width:geometry.size.width,height:geometry.size.height)
                            } else { placeholder }
                        } else if cachesFeedImage {
                            PlayerFeedRemoteImage(url: url, maxPixel: 1200, placeholder: { placeholder }, failure: { placeholder })
                                .frame(width:geometry.size.width,height:geometry.size.height).clipped()
                        } else {
                            CYAsyncImage(url:url,transaction:Transaction(animation:reduceMotion ? nil : QuestifyMotion.content)) { phase in
                                if let image=phase.image {
                                    image.resizable().scaledToFill().transition(.opacity)
                                } else { placeholder }
                            }
                            .frame(width:geometry.size.width,height:geometry.size.height).clipped()
                        }
                    } else { placeholder }
                }
                .frame(width:geometry.size.width,height:geometry.size.height)
            }.accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.hero, style:.continuous))
        .contentShape(RoundedRectangle(cornerRadius: CYRadius.hero, style:.continuous))
    }
    @ViewBuilder private var placeholder:some View {
        if let fallbackArtwork {
            fallbackArtwork.resizable().scaledToFit().frame(maxWidth:160,maxHeight:160).padding(28)
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
                .accessibilityHidden(true)
        } else { glyphPlaceholder }
    }
    private var glyphPlaceholder:some View {
        Image(systemName:fallbackSymbol).font(.largeTitle.weight(.light)).imageScale(.large)
            .foregroundStyle(CYDS.Tone.text.opacity(0.2)).padding(28)
            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing)
            .accessibilityHidden(true)
    }
}

/// Photo-card metadata retains a spoken label and does not depend on color for meaning.
struct QuestifyImageEntityMetadata:View {
    let label:LocalizedStringKey
    let value:String
    let systemImage:String
    var body:some View {
        Label { Text(verbatim:value).fixedSize(horizontal:false,vertical:true) } icon: { Image(systemName:systemImage).accessibilityHidden(true) }
            .foregroundStyle(CYDS.Tone.onMedia)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(Text(label)+Text(verbatim:": "+value))
    }
}

/// Feed-card text shared by home, route and activity lists (mini-program `v2-status`).
/// Missing values return nil so the card leaves them out instead of printing a placeholder.
enum QuestifyCardText {
    /// The moment of a server time and the zone it is shown in. A text without a zone is China time and follows the
    /// event rule (`CheinZone.eventFallback`, QA-437), so the sign-up sheet says the time of the event page; a day
    /// without a time stays the server's day. An explicit offset shows in local time.
    static func moment(_ raw: String?, sourceTimeZone: TimeZone? = nil, displayTimeZone: TimeZone,
                       market: String? = CheinRoutePrice.market()) -> (date: Date, zone: TimeZone)? {
        if let absolute = HomeFeedDate.parse(raw, sourceTimeZone: sourceTimeZone) { return (absolute, displayTimeZone) }
        guard let date = HomeFeedDate.parse(raw, sourceTimeZone: CheinZone.beijing) else { return nil }
        let dayOnly = !(raw ?? "").contains(":")
        return (date, dayOnly ? CheinZone.beijing : CheinZone.fixed(CheinZone.eventFallback(phone: displayTimeZone, market: market)))
    }

    static func date(_ raw: String?, sourceTimeZone: TimeZone? = nil, locale: Locale, displayTimeZone: TimeZone,
                     market: String? = CheinRoutePrice.market()) -> String? {
        guard let (date, zone) = moment(raw, sourceTimeZone: sourceTimeZone, displayTimeZone: displayTimeZone, market: market)
        else { return nil }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = zone
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day().hour().minute().locale(locale)
        if calendar.component(.year, from: date) != calendar.component(.year, from: Date()) {
            style = Date.FormatStyle.dateTime.year().month(.abbreviated).day().hour().minute().locale(locale)
        }
        style.timeZone = zone
        return date.formatted(style)
    }
    /// US r2: the price with its currency's own symbol (`¥12.50` / `$12.50`) from the shared formatter;
    /// the list contract carries no currency yet, so the shared CNY default applies.
    static func amount(_ value: Decimal?, currencyCode: String? = nil, locale: Locale) -> String? {
        guard let value, value >= 0 else { return nil }
        return LocaleDisplay.money(value, currencyCode: currencyCode, locale: locale)
    }
    static func metaLine(date: String?, place: String?) -> String? {
        let parts = [date, place?.trimmingCharacters(in: .whitespacesAndNewlines)].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// One date · place line and the starting price. `onArtwork` is for text over a cover scrim.
struct QuestifyCardSummary: View {
    let meta: String?
    let price: String?
    var onArtwork = false
    var body: some View {
        if let meta {
            Text(verbatim: meta).font(.subheadline)
                .foregroundStyle(onArtwork ? AnyShapeStyle(CYDS.Tone.onMedia.opacity(0.8)) : AnyShapeStyle(.secondary))
                .fixedSize(horizontal: false, vertical: true)
        }
        if let price {
            Text("activity.pinned.price \(price)").font(.headline).monospacedDigit()
        }
    }
}

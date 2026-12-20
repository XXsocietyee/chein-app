import SwiftUI
import UIKit

/// Owner decision #3. 成为商家 is an intro. Merchant tools stay in the mini-program.
struct MerchantMiniProgramIntroView: View {
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @State private var copied = false

    private var chinese: Bool { locale.language.languageCode?.identifier != "en" }

    var body: some View {
        List {
            Section {
                Text(verbatim: chinese ? "商家后台在小程序里完成。" : "Merchant tools stay in the mini-program.")
                    .font(.body)
                LabeledContent(chinese ? "小程序页面" : "Mini-program page") {
                    Text(verbatim: OwnerDecisionV1.merchantApplyMiniProgramPath)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                }
            }
            Section {
                Button(chinese ? "打开微信" : "Open WeChat") {
                    if let url = URL(string: "weixin://") { openURL(url) }
                }
                .accessibilityIdentifier("merchant.intro.openWeChat")
                Button(copied ? (chinese ? "已复制" : "Copied") : (chinese ? "复制页面路径" : "Copy page path")) {
                    UIPasteboard.general.string = OwnerDecisionV1.merchantApplyMiniProgramPath
                    copied = true
                }
                .accessibilityIdentifier("merchant.intro.copyPath")
            }
        }
        .navigationTitle(chinese ? "成为商家" : "Become a merchant")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("merchant.intro")
    }
}

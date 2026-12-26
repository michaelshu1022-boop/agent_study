import AppIntents
import SwiftUI
import WidgetKit

/// iOS 18+ Control Center & Action Button control providing 1-tap entry into the 30-second
/// flashcard review loop. Gated via `if #available(iOS 18.0, *)` in `AgentStudyWidgetBundle`.
@available(iOS 18.0, *)
struct QuickReviewControlWidget: ControlWidget {
    static let kind = "com.michaelshu.agentstudy.control.quickReview"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: LaunchQuickReviewIntent()) {
                Label("30 秒复盘", systemImage: "bolt.circle.fill")
            }
        }
        .displayName("30 秒闪卡复盘")
        .description("从控制中心或操作按钮一键直达今日闪卡复盘。")
    }
}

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
                Label("快速复习", systemImage: "bolt.circle.fill")
            }
        }
        .displayName("快速复习")
        .description("从控制中心或操作按钮一键开始今日闪卡复习。")
    }
}

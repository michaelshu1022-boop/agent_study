import SwiftUI
import WidgetKit

/// Track B pure SwiftUI extension entry point (`APPLICATION_EXTENSION_API_ONLY = YES`).
@main
struct AgentStudyWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyFlashcardWidget()
        QuickFocusLockScreenWidget()
        #if canImport(ActivityKit)
        StudySessionLiveActivityWidget()
        #endif
        if #available(iOS 18.0, *) {
            QuickReviewControlWidget()
        }
    }
}

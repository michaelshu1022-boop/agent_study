import SwiftUI
import WidgetKit

/// Track B pure SwiftUI extension entry point (`APPLICATION_EXTENSION_API_ONLY = YES`, zero UIKit).
@main
struct AgentStudyWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyFlashcardWidget()
        #if canImport(ActivityKit)
        StudySessionLiveActivityWidget()
        #endif
    }
}

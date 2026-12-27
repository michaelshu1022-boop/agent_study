import Foundation

/// Deliverable capstone project checklist state and objective rubric progress
/// hoisted as a sibling extension so `AppStateStore.swift` stays compact.
@MainActor
extension AppStateStore {
    public func completedCapstoneCheckIDs(for projectID: String) -> Set<String> {
        guard let project = CapstoneProjectCatalog.project(withID: projectID) else {
            return []
        }
        let validIDs = Set(project.checklist.map(\.id))
        return (completedCapstoneChecks[projectID] ?? []).intersection(validIDs)
    }

    public func toggleCapstoneCheck(projectID: String, checkID: String) {
        guard let project = CapstoneProjectCatalog.project(withID: projectID) else { return }
        let validIDs = Set(project.checklist.map(\.id))
        guard validIDs.contains(checkID) else { return }

        var updated = (completedCapstoneChecks[projectID] ?? []).intersection(validIDs)
        if !updated.insert(checkID).inserted {
            updated.remove(checkID)
        }
        if updated.isEmpty {
            completedCapstoneChecks.removeValue(forKey: projectID)
        } else {
            completedCapstoneChecks[projectID] = updated
        }

        let now = Date.now
        Task { [weak self] in
            await self?.persistAndSync(now: now, forceWidgetReload: false)
        }
    }

    public var verifiedCapstoneCount: Int {
        CapstoneProjectCatalog.allProjects.reduce(0) { count, project in
            let completed = completedCapstoneCheckIDs(for: project.id)
            let result = CapstoneEvaluationEngine.evaluate(
                project: project,
                completedCheckIDs: completed
            )
            return count + (result.status == .verified ? 1 : 0)
        }
    }

    public var totalCompletedCapstoneChecks: Int {
        CapstoneProjectCatalog.allProjects.reduce(0) { count, project in
            count + completedCapstoneCheckIDs(for: project.id).count
        }
    }

    public var totalCapstoneChecks: Int {
        CapstoneProjectCatalog.allProjects.reduce(0) { count, project in
            count + project.checklist.count
        }
    }
}

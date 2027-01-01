import AppKit
import Combine
import Foundation
import SwiftUI

struct TodoItem: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    let createdAt: Date

    init(id: UUID = UUID(), title: String, createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
    }
}

struct CompletedTodoUndo: Identifiable, Equatable {
    let id: UUID
    let item: TodoItem
    let originalIndex: Int

    init(item: TodoItem, originalIndex: Int) {
        self.id = UUID()
        self.item = item
        self.originalIndex = originalIndex
    }
}

final class TodoService: ObservableObject {
    @Published private(set) var items: [TodoItem] = []
    @Published private(set) var completingIDs: Set<UUID> = []
    @Published private(set) var activeUndoToast: CompletedTodoUndo? = nil

    private var undoStack: [CompletedTodoUndo] = []
    private var toastDismissWorkItem: DispatchWorkItem?
    private let storageURL: URL

    /// Active (non-completing) task count — decrements immediately on check so badges stay snappy.
    var pendingCount: Int {
        max(0, items.filter { !completingIDs.contains($0.id) }.count)
    }

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        let dir = appSupport.appendingPathComponent("NotchFlow", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.storageURL = dir.appendingPathComponent("todos.json")
        load()
    }

    // MARK: - Task Actions

    @discardableResult
    func addTask(_ rawTitle: String) -> Bool {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let newItem = TodoItem(title: trimmed)
        withAnimation(NotchSpring.fluid) {
            items.insert(newItem, at: 0)
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
        save()
        return true
    }

    /// Marks a task as currently running its 4-stage magical completion animation.
    /// Returns `false` if the task is already completing (guards rapid double-clicks cleanly).
    func beginCompleting(_ id: UUID) -> Bool {
        guard !completingIDs.contains(id),
              items.contains(where: { $0.id == id }) else {
            return false
        }
        completingIDs.insert(id)
        return true
    }

    /// Called after the row's 4-stage magical completion & collapse finishes (~650ms).
    func finalizeCompletion(_ id: UUID) {
        completingIDs.remove(id)
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }

        let removed = items[index]
        withAnimation(NotchSpring.fluid) {
            items.remove(at: index)
        }
        pushUndo(item: removed, originalIndex: index)
        save()
    }

    /// Immediate delete (via subtle hover remove button), still recoverable via Undo toast.
    func deleteTask(_ id: UUID) {
        completingIDs.remove(id)
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }

        let removed = items[index]
        withAnimation(NotchSpring.fluid) {
            items.remove(at: index)
        }
        pushUndo(item: removed, originalIndex: index)
        save()
    }

    func undoLastCompletion() {
        toastDismissWorkItem?.cancel()
        toastDismissWorkItem = nil

        guard let entry = undoStack.popLast() else {
            withAnimation(NotchSpring.snappy) {
                activeUndoToast = nil
            }
            return
        }

        let insertIdx = max(0, min(entry.originalIndex, items.count))
        withAnimation(NotchSpring.fluid) {
            items.insert(entry.item, at: insertIdx)
            activeUndoToast = undoStack.last
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
        save()

        if activeUndoToast != nil {
            scheduleUndoToastDismiss()
        }
    }

    func dismissUndoToast() {
        toastDismissWorkItem?.cancel()
        toastDismissWorkItem = nil
        withAnimation(NotchSpring.snappy) {
            activeUndoToast = nil
        }
    }

    // MARK: - Undo Toast Scheduling

    private func pushUndo(item: TodoItem, originalIndex: Int) {
        let entry = CompletedTodoUndo(item: item, originalIndex: originalIndex)
        undoStack.append(entry)
        if undoStack.count > 12 {
            undoStack.removeFirst()
        }
        withAnimation(NotchSpring.snappy) {
            activeUndoToast = entry
        }
        scheduleUndoToastDismiss()
    }

    private func scheduleUndoToastDismiss() {
        toastDismissWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            withAnimation(NotchSpring.snappy) {
                self.activeUndoToast = nil
            }
        }
        toastDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: work)
    }

    // MARK: - Local JSON Persistence

    private func save() {
        // Persist all active items excluding any mid-completion items so a force-quit never resurrects a checked task
        let persistable = items.filter { !completingIDs.contains($0.id) }
        do {
            let data = try JSONEncoder().encode(persistable)
            try data.write(to: storageURL, options: [.atomic])
        } catch {
            // Silently ignore transient disk write errors
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([TodoItem].self, from: data) else {
            return
        }
        items = decoded
    }
}

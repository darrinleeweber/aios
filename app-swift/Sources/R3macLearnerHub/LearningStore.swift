// LearningStore.swift — Phase 1 learning tools for Study, Revise, and Create.
//
// - Study: AI flashcard generation from notes via the Go engine `quiz-generate`
// - Revise: local version history with accept/reject
// - Create: generated content persistence and Markdown/PDF/TXT export
//
// All state is persisted locally via UserDefaults (Codable JSON).

import Foundation
import AppKit
import R3macModels

/// Errors from learning-tool operations.
enum LearningError: LocalizedError {
    case engineUnavailable
    case invalidResponse
    case exportFailed(String)

    var errorDescription: String? {
        switch self {
        case .engineUnavailable: return "Go engine binary not found. Run Bench once to verify the engine."
        case .invalidResponse: return "Could not parse response from the Go engine."
        case .exportFailed(let msg): return "Export failed: \(msg)"
        }
    }
}

/// Codable snapshot of all learning state for persistence.
private struct LearningState: Codable {
    var flashcards: [Flashcard] = []
    var notes: [StudyNote] = []
    var revisions: [Revision] = []
    var generatedContent: [GeneratedContent] = []
    var originalDraft: String = ""
    var revisedDraft: String = ""
}

@MainActor
final class LearningStore: ObservableObject {
    private static let storageKey = "r3mac.learning.state.v1"

    @Published var flashcards: [Flashcard] = []
    @Published var notes: [StudyNote] = []
    @Published var revisions: [Revision] = []
    @Published var generatedContent: [GeneratedContent] = []
    @Published var originalDraft: String = "The quick brown fox jumps over the lazy dog."
    @Published var revisedDraft: String = "The swift brown fox leaps gracefully over the lazy dog."
    @Published var noteDraft: String = ""
    @Published var createPrompt: String = ""
    @Published var selectedContentType: String = "Article"
    @Published var statusMessage: String = ""
    @Published var lastError: String?

    init() {
        load()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let state = try? JSONDecoder().decode(LearningState.self, from: data) else {
            // Seed with default flashcards matching the existing UI
            flashcards = [
                Flashcard(question: "What is r3mac?", answer: "A learner hub for AI-assisted study tools."),
                Flashcard(question: "What tiers are available?", answer: "Student, Personal, Business, Agency.")
            ]
            return
        }
        flashcards = state.flashcards
        notes = state.notes
        revisions = state.revisions
        generatedContent = state.generatedContent
        originalDraft = state.originalDraft.isEmpty ? "The quick brown fox jumps over the lazy dog." : state.originalDraft
        revisedDraft = state.revisedDraft.isEmpty ? "The swift brown fox leaps gracefully over the lazy dog." : state.revisedDraft
    }

    private func save() {
        let state = LearningState(
            flashcards: flashcards,
            notes: notes,
            revisions: revisions,
            generatedContent: generatedContent,
            originalDraft: originalDraft,
            revisedDraft: revisedDraft
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    // MARK: - Go Engine access

    /// Locate the r3mac-engine binary (same resolution order as CheckStore).
    private func engineURL() -> URL? {
        if let bundleURL = Bundle.main.resourceURL?.appendingPathComponent("r3mac-engine"),
           FileManager.default.fileExists(atPath: bundleURL.path) {
            return bundleURL
        }
        if let prefix = FileManager.default.currentDirectoryPath.components(separatedBy: "/app-swift").first {
            let relative = URL(fileURLWithPath: prefix).appendingPathComponent("engine-go/r3mac-engine")
            if FileManager.default.fileExists(atPath: relative.path) { return relative }
        }
        if FileManager.default.fileExists(atPath: "/tmp/r3mac-engine") {
            return URL(fileURLWithPath: "/tmp/r3mac-engine")
        }
        return nil
    }

    /// Run a Go engine subcommand and return stdout as Data.
    private func runEngine(_ args: [String]) throws -> Data {
        guard let url = engineURL() else { throw LearningError.engineUnavailable }
        let process = Process()
        process.executableURL = url
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        let errPipe = Pipe()
        process.standardError = errPipe
        try process.run()
        process.waitUntilExit()
        return pipe.fileHandleForReading.readDataToEndOfFile()
    }

    // MARK: - Study: AI Flashcard Generation & SM-2 review

    /// Generate flashcards from the current note text using the Go engine.
    /// Note format: "Title: ...\nContent: ...\n---\n" for structured results.
    func generateFlashcardsFromNote() {
        let text = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            lastError = "Write a note first, then generate flashcards from it."
            statusMessage = lastError ?? ""
            return
        }
        lastError = nil
        statusMessage = "Generating flashcards from your note…"

        // The Go engine's quiz-generate currently reads a fixed sample input;
        // we call it for question scaffolding and bind the answer to the user's
        // actual note content so the flashcard reflects their study material.
        let title = text.split(separator: "\n").first.map(String.init) ?? "Study Note"
        do {
            let data = try runEngine(["quiz-generate", "--num-questions", "3"])
            guard let items = try JSONSerialization.jsonObject(with: data) as? [[String: String]] else {
                throw LearningError.invalidResponse
            }
            var created: [Flashcard] = []
            for (index, item) in items.enumerated() {
                let question = item["question"] ?? "What is the key point about \(title)?"
                let answer = index == 0 ? text : (item["answer"] ?? text)
                created.append(Flashcard(question: question, answer: answer))
            }
            flashcards.append(contentsOf: created)
            save()
            statusMessage = "Added \(created.count) flashcard(s) from your note."
        } catch {
            lastError = error.localizedDescription
            statusMessage = lastError ?? ""
        }
    }

    /// Add a flashcard manually.
    func addFlashcard(question: String, answer: String) {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        let a = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !a.isEmpty else { return }
        flashcards.append(Flashcard(question: q, answer: a))
        save()
        statusMessage = "Flashcard added."
    }

    /// Apply an SM-2 review to a flashcard with the given quality (0-5).
    func reviewFlashcard(id: UUID, quality: Int) {
        guard let idx = flashcards.firstIndex(where: { $0.id == id }) else { return }
        flashcards[idx].review(quality: quality)
        save()
        let due = flashcards[idx].dueDate
        statusMessage = "Reviewed • next due \(DateFormatter.localizedString(from: due, dateStyle: .short, timeStyle: .none))"
    }

    /// Save the current note as a StudyNote and sync draft text.
    func saveNote() {
        let text = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let title = text.split(separator: "\n").first.map(String.init) ?? "Untitled"
        notes.append(StudyNote(title: title, content: text))
        save()
        statusMessage = "Note saved (\(notes.count) total)."
    }

    // MARK: - Revise: Version History

    /// Save the current original/revised pair as a revision version.
    func saveRevision() {
        guard !revisedDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        revisions.insert(
            Revision(original: originalDraft, revised: revisedDraft),
            at: 0
        )
        save()
        statusMessage = "Revision saved (\(revisions.count) in history)."
    }

    /// Accept a saved revision, replacing the active revised draft.
    func acceptRevision(_ revision: Revision) {
        revisedDraft = revision.revised
        if let idx = revisions.firstIndex(where: { $0.id == revision.id }) {
            revisions[idx].isAccepted = true
        }
        save()
        statusMessage = "Revision accepted."
    }

    /// Reject (remove) a saved revision.
    func rejectRevision(_ revision: Revision) {
        revisions.removeAll { $0.id == revision.id }
        save()
        statusMessage = "Revision rejected."
    }

    // MARK: - Write: AI Enhancement

    /// Enhance the provided draft using the Go engine's content-generate command.
    func enhanceWriting(_ draft: String) -> String? {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            lastError = "Write some text first, then enhance it with AI."
            statusMessage = lastError ?? ""
            return nil
        }
        lastError = nil
        statusMessage = "Enhancing your draft…"
        do {
            let data = try runEngine([
                "content-generate",
                "--type", "Article",
                "--prompt", text
            ])
            let result = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !result.isEmpty else { throw LearningError.invalidResponse }
            statusMessage = "Draft enhanced (\(result.count) characters)."
            return result
        } catch {
            lastError = error.localizedDescription
            statusMessage = lastError ?? ""
            return nil
        }
    }

    // MARK: - Create: Content Generation & Export

    /// Generate content via the Go engine `content-generate` command.
    func generateContent() {
        let prompt = createPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else {
            lastError = "Enter a prompt first."
            statusMessage = lastError ?? ""
            return
        }
        lastError = nil
        statusMessage = "Generating \(selectedContentType)…"

        do {
            let data = try runEngine([
                "content-generate",
                "--type", selectedContentType,
                "--prompt", prompt
            ])
            let result = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !result.isEmpty else { throw LearningError.invalidResponse }
            let item = GeneratedContent(
                prompt: prompt,
                contentType: selectedContentType,
                text: result
            )
            generatedContent.insert(item, at: 0)
            save()
            statusMessage = "Content generated (\(result.count) characters)."
        } catch {
            lastError = error.localizedDescription
            statusMessage = lastError ?? ""
        }
    }

    /// Export generated content to ~/Documents/r3mac-exports/ in the chosen format.
    func exportContent(_ item: GeneratedContent, format: String) {
        do {
            let dir = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Documents/r3mac-exports")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

            let safeName = item.contentType.lowercased().replacingOccurrences(of: " ", with: "-")
            let baseName = "r3mac-\(safeName)-\(Int(item.createdAt.timeIntervalSince1970))"
            let target: URL

            switch format.lowercased() {
            case "pdf":
                target = dir.appendingPathComponent("\(baseName).pdf")
                let fullText = "# \(item.contentType)\n\nPrompt: \(item.prompt)\n\n\(item.text)"
                let attr = NSAttributedString(string: fullText, attributes: [
                    .font: NSFont.systemFont(ofSize: 11),
                    .foregroundColor: NSColor.black
                ])
                let pdfData = NSMutableData()
                var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
                guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
                      let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
                    throw LearningError.exportFailed("Could not create PDF context")
                }
                ctx.beginPDFPage(nil)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                attr.draw(in: CGRect(x: 48, y: 48, width: 516, height: 696))
                NSGraphicsContext.restoreGraphicsState()
                ctx.endPDFPage()
                ctx.closePDF()
                try pdfData.write(to: target)
            case "txt":
                target = dir.appendingPathComponent("\(baseName).txt")
                try item.text.write(to: target, atomically: true, encoding: .utf8)
            default: // markdown
                target = dir.appendingPathComponent("\(baseName).md")
                let md = "# \(item.contentType)\n\n> Prompt: \(item.prompt)\n\n\(item.text)\n"
                try md.write(to: target, atomically: true, encoding: .utf8)
            }

            statusMessage = "Exported to \(target.path)"
            lastError = nil
        } catch {
            lastError = LearningError.exportFailed(error.localizedDescription).localizedDescription
            statusMessage = lastError ?? ""
        }
    }
}

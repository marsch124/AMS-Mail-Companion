import Foundation
import FoundationModels
import MailCompanionCore

/// What the on-device model is asked for. It never decides dates: it only hands back the time words as written.
@Generable(description: "What a person is looking for in their mail")
struct SentenceAnswer {
    @Guide(description: "Name of the sender exactly as written in the sentence, empty when none is named") var from: String
    @Guide(description: "The words about time exactly as written in the sentence, such as 'last spring' or 'in March 2025', empty when no time is named") var timeWords: String
    @Guide(description: "True when the sentence asks for a mail with a file, attachment, pdf or photo") var hasAttachment: Bool
    @Guide(description: "One to three key words from the sentence to look for in the mail, no filler words, empty when none") var words: String
}

extension AppModel {
    /// Return in the search field: reads the typed sentence and turns it into the search's own filters. Free, on this Mac only.
    func understandSearch() {
        let sentence = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canUnderstandSearch else { return }
        // A new sentence typed over an understood one: the new one is read.
        sentenceTyped = nil; sentenceLine = nil; sentenceBusy = false
        let now = Date()
        let rules = SentenceRules.read(sentence, now: now)
        var shown = rules
        applySentence(rules, sentence: sentence)
        guard SentenceReader.isAvailable else { return }
        sentenceBusy = true
        Task { [weak self] in
            let answer = await SentenceReader.ask(sentence)
            guard let self, self.sentenceTyped == sentence else { return }     // the user moved on: drop the late answer
            self.sentenceBusy = false
            // Words or filters edited while the Mac was reading: the user's own edits win.
            guard self.searchText.trimmingCharacters(in: .whitespacesAndNewlines) == SentenceReader.appliedWords, self.searchFilters == SentenceReader.appliedFilters else { return }
            if let answer {
                let merged = SentenceRules.merge(answer, with: rules, sentence: sentence, now: now)
                if merged != shown { shown = merged; self.applySentence(merged, sentence: sentence) }
            }
        }
    }

    /// True when the search field holds a sentence that has not been read yet (the key words left by a reading do not count).
    var canUnderstandSearch: Bool {
        let typed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return SentenceRules.looksLikeSentence(typed) && !(sentenceTyped != nil && typed == SentenceReader.appliedWords)
    }

    /// Back to the words as typed, filters gone.
    func forgetSentence() {
        guard let typed = sentenceTyped else { return }
        sentenceTyped = nil; sentenceLine = nil; sentenceBusy = false
        var f = searchFilters
        f.from = nil; f.after = nil; f.before = nil; f.hasAttachment = false
        searchFilters = f
        searchText = typed
    }

    private func applySentence(_ plan: SentencePlan, sentence: String) {
        sentenceTyped = sentence
        var f = searchFilters                                                    // keeps folderID as it was
        f.from = plan.from; f.after = plan.after; f.before = plan.before; f.hasAttachment = plan.hasAttachment
        searchFilters = f
        SentenceReader.appliedFilters = f
        SentenceReader.appliedWords = plan.words.trimmingCharacters(in: .whitespacesAndNewlines)
        searchText = plan.words
        sentenceLine = SentenceRules.line(for: plan)
    }
}

/// Apple's on-device language model. Nothing leaves the Mac.
@MainActor
enum SentenceReader {
    private static let instructions = """
        You turn one sentence about a mail someone is looking for into search parts. Pull out the sender, the words about time exactly as written, \
        and a few key words. Never invent anything: leave a field empty when the sentence does not say it.
        """
    private static var warm: LanguageModelSession?
    /// The key words the last reading left in the search field.
    static var appliedWords: String?
    static var appliedFilters: SearchQuery?

    static var isAvailable: Bool { SystemLanguageModel.default.isAvailable }

    /// Called when the search field gets the focus: the first answer is quicker.
    static func prewarm() {
        guard isAvailable, warm == nil else { return }
        let s = LanguageModelSession(instructions: instructions)
        s.prewarm()
        warm = s
    }

    /// One question, 20 seconds at most. nil on any trouble (the rules' reading simply stays).
    static func ask(_ sentence: String) async -> SentenceRules.ModelAnswer? {
        guard isAvailable else { return nil }
        let session = warm ?? LanguageModelSession(instructions: instructions)
        warm = nil
        let work = Task { () -> SentenceRules.ModelAnswer? in
            guard let r = try? await session.respond(to: sentence, generating: SentenceAnswer.self) else { return nil }
            return SentenceRules.ModelAnswer(from: r.content.from, timeWords: r.content.timeWords, hasAttachment: r.content.hasAttachment, words: r.content.words)
        }
        let timer = Task { try? await Task.sleep(for: .seconds(20)); work.cancel() }
        let answer = await work.value
        timer.cancel()
        return answer
    }
}

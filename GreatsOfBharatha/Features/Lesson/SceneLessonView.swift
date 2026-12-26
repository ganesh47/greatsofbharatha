import SwiftUI

struct SceneLessonView: View {
    let scene: StoryScene
    var initialKnowledgeEntry: ChapterKnowledgeEntryMode?
    @State private var nextChapter: StoryScene?

    // Advancing replaces the lesson in this destination. Done always leaves the journey.
    var body: some View {
        let current = nextChapter ?? scene
        ChapterLesson(scene: current, initialKnowledgeEntry: nextChapter == nil ? initialKnowledgeEntry : nil) {
            nextChapter = $0
        }
        .id(current.id)
    }
}

private struct ChapterLesson: View {
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let scene: StoryScene
    let initialKnowledgeEntry: ChapterKnowledgeEntryMode?
    let onNext: (StoryScene) -> Void
    @State private var currentPlaceIndex = 0
    @State private var point: LessonResumePoint?
    @State private var selectedChoiceID: String?
    @State private var feedback: String?
    @State private var correct = false
    @State private var usedHelp = false
    @AccessibilityFocusState private var readingFeedback: Bool
    @State private var shuffledChoices: [AuthoredLessonChoice] = []
    @State private var completionEventID = UUID()

    private var plan: SceneLearningPlan { SampleContent.learningPlan(for: scene) }
    private var discoveryContent: ChapterDiscoveryContent? { ChapterDiscoveryContent.chapter(sceneID: scene.id) }
    private var phase: LessonResumePhase { point?.phase ?? .story }
    private var calm: Bool { reduceMotion || appModel.parentSettings.calmTransitionsEnabled }
    private var challenge: RecallChallenge? {
        appModel.content.activeHeroArc.scene(withID: scene.id)?.primaryRecallChallenge
    }
    private var places: [Place] {
        scene.mapAnchors.compactMap { id in appModel.content.places.first(where: { $0.id == id }) }
    }
    private var nextScene: StoryScene? {
        guard let index = appModel.content.scenes.firstIndex(where: { $0.id == scene.id }),
              appModel.content.scenes.indices.contains(index + 1) else { return nil }
        return appModel.content.scenes[index + 1]
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: GBSpacing.medium) {
                    Text(phaseTitle).font(.headline).accessibilityIdentifier("scene-phase-progress").id("scene-top")
                    switch phase {
                    case .story: story
                    case .place: placeStep
                    case .recall: recall
                    case .reward: reward
                    }
                }
                .padding(GBSpacing.medium)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("scene-lesson-scroll")
            .background(GBColor.Background.app)
            .onChange(of: phase) { _, _ in proxy.scrollTo("scene-top", anchor: .top) }
            .onChange(of: currentPlaceIndex) { _, _ in proxy.scrollTo("scene-top", anchor: .top) }
            .onChange(of: point?.selectedPlaceChoiceIDs) { previous, current in
                guard phase == .place, let previous, let current, current.count >= previous.count else { return }
                proxy.scrollTo("fort-check", anchor: .bottom)
            }
            .onChange(of: point?.solvedPlaceIDs) { previous, current in
                guard phase == .place, let previous, let current, current.count > previous.count else { return }
                proxy.scrollTo("fort-success", anchor: .center)
            }
            .onChange(of: feedback) { _, message in
                guard message != nil, phase == .recall else { return }
                proxy.scrollTo("recall-result", anchor: .center)
                readingFeedback = true
            }
        }
        .navigationTitle("Chapter \(scene.number)")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(width == .compact ? .hidden : .automatic, for: .tabBar)
#endif
        .onAppear(perform: restore)
    }

    private var phaseTitle: String {
        switch phase {
        case .story: "Step 1 of 4: Discover the story"
        case .place: "Step 2 of 4: Fort detective"
        case .recall: "Step 3 of 4: Try your memory"
        case .reward: "Step 4 of 4: Your keepsake"
        }
    }

    private var story: some View {
        VStack(alignment: .leading, spacing: GBSpacing.medium) {
            LessonSceneArt(plan: plan)
            Text(scene.title).gbTitle()
            Text(scene.childSafeSummary).gbStory()
            Text(plan.teachingText).gbStory().accessibilityIdentifier("lesson-key-fact")
            GBGlossaryTray(terms: GBGlossaryTerm.matching(scene.childSafeSummary + " " + plan.teachingText))
            LearningNarrationControls(id: scene.id + "-story", text: scene.childSafeSummary + " " + plan.teachingText)
            Button("Move to place clues") { advance(.place) }
                .buttonStyle(.gbPrimary(.story))
                .accessibilityIdentifier("story-continue-after-reading")
            if let sessionID = point?.sessionID {
                ChapterKnowledgeChapterLinks(sceneID: scene.id, sessionID: sessionID, initialEntry: initialKnowledgeEntry)
            }
            if let discoveryContent { ChapterStoryDiscoveryView(content: discoveryContent) }
            Button("Move to place clues") { advance(.place) }
                .buttonStyle(.gbPrimary(.story))
                .accessibilityIdentifier("story-move-to-place-clues-button")
        }
    }

    private var placeStep: some View {
        VStack(alignment: .leading, spacing: GBSpacing.medium) {
            if places.indices.contains(currentPlaceIndex) {
                let place = places[currentPlaceIndex]
                Text("Place \(currentPlaceIndex + 1) of \(places.count)").gbBody()
                OfflineFortChallenge(target: place, candidates: candidates(for: place),
                    authoredClue: discoveryContent?.placeClue(placeID: place.id),
                    selectedPlaceID: Binding(get: { point?.selectedPlaceChoiceIDs[place.id] }, set: { id in mutatePoint { $0.selectedPlaceChoiceIDs[place.id] = id } }),
                    solvedPlaceIDs: Binding(get: { point?.solvedPlaceIDs ?? [] }, set: { ids in mutatePoint { $0.solvedPlaceIDs = ids } }),
                    helpedPlaceIDs: Binding(get: { point?.helpedPlaceIDs ?? [] }, set: { ids in mutatePoint { $0.helpedPlaceIDs = ids } })) { support in
                        guard let sessionID = point?.sessionID else { return }
                        appModel.lessonStore.recordLearningOutcome(subjectID: place.id, subjectType: .location,
                            activity: .recall, wasSuccessful: true, support: support, mastery: .understood,
                            promptType: .eventToPlaceMatch, detail: "Found a fort from an authored clue on the offline board",
                            eventID: LearningMapEvidenceIdentity.eventID(placeID: place.id, sessionID: sessionID),
                            sessionID: point?.sessionID)
                    }.id(place.id)
                if currentPlaceIndex < places.count - 1 {
                    Button("Find the next place") { currentPlaceIndex += 1 }
                        .buttonStyle(.gbPrimary(.place))
                        .disabled(point?.solvedPlaceIDs.contains(place.id) != true)
                        .accessibilityIdentifier("place-clues-next-button")
                }
            }
            if currentPlaceIndex >= places.count - 1 {
                Button("Got it! Try my memory") { advance(.recall) }
                    .buttonStyle(.gbPrimary(.place))
                    .disabled(!places.allSatisfy { point?.solvedPlaceIDs.contains($0.id) == true })
                    .accessibilityIdentifier("place-clues-got-it-button")
            }
        }
    }

    private func candidates(for target: Place) -> [Place] {
        LearningAtlasContent.candidates(for: target, places: appModel.content.places)
    }

    private var recall: some View {
        VStack(alignment: .leading, spacing: GBSpacing.medium) {
            Text(challenge?.prompt ?? scene.recallPrompt.question).gbTitle()
            LearningNarrationControls(id: scene.id + "-question", text: challenge?.prompt ?? scene.recallPrompt.question)
            if correct, let answer = plan.correctChoice {
                Label(answer.title, systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(GBColor.Place.primary)
                    .accessibilityLabel("Correct answer, " + answer.title)
                    .accessibilityIdentifier("recall-confirmed-answer")
            } else {
                recallChoices
            }
            if !correct {
                Button("Check my choice", action: check)
                    .buttonStyle(.gbPrimary(.story))
                    .disabled(selectedChoiceID == nil)
                    .accessibilityIdentifier("recall-check-button")
                Button("Help me remember") {
                    usedHelp = true
                    mutatePoint { $0.revealedHintLevel = max(1, $0.revealedHintLevel) }
                    feedback = plan.teachingText
                }.buttonStyle(.bordered).frame(minHeight: GBTouch.button)
            }
            if let feedback {
                Text(feedback).gbStory().accessibilityIdentifier("recall-feedback")
                    .id("recall-result")
                    .accessibilityFocused($readingFeedback)
                LearningNarrationControls(id: scene.id + "-feedback", text: feedback)
            }
            if correct {
                Button("Collect my keepsake") { advance(.reward) }
                    .buttonStyle(.gbPrimary(.chronicle))
                    .accessibilityIdentifier("recall-reward-button")
            }
        }
    }

    private var recallChoices: some View {
        ForEach(shuffledChoices) { choice in
            Button { selectedChoiceID = choice.id; feedback = nil } label: {
                HStack {
                    Text(choice.title).gbHeadline()
                    Spacer()
                    Image(systemName: selectedChoiceID == choice.id ? "checkmark.circle.fill" : "circle")
                }.frame(minHeight: GBTouch.button)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("recall-choice-" + choice.id)
            .accessibilityValue(selectedChoiceID == choice.id ? "Selected" : "Not selected")
        }
    }

    private var reward: some View {
        VStack(alignment: .leading, spacing: GBSpacing.medium) {
            if let item = appModel.content.rewards.first(where: { $0.id == scene.rewardID }) {
                GBRewardReveal(title: item.title, subtitle: appModel.content.keepsakeCaption(for: scene), iconName: "book.closed.fill",
                    quote: item.meaning, mastery: .understood, onDismiss: nil)
                LearningNarrationControls(id: scene.id + "-reward", text: "Your keepsake: " + item.title + ". " + item.meaning)
                NavigationLink {
                    ChronicleView(rewards: appModel.content.rewards, highlightRewardID: item.id)
                } label: { Label("See in my Album", systemImage: "book.closed.fill") }
                .buttonStyle(.gbPrimary(.chronicle)).accessibilityIdentifier("reward-album-button")
            }
            Button("All done") {
                finishSession()
                dismiss()
            }.buttonStyle(.bordered).accessibilityIdentifier("reward-done-button")
            if let nextScene {
                Button("Next adventure: \(nextScene.title)") {
                    finishSession()
                    onNext(nextScene)
                }
                .buttonStyle(.gbPrimary(.story))
                .accessibilityIdentifier("reward-next-button")
            }
        }
    }

    private func finishSession() {
        guard appModel.lessonStore.resumePoint(for: scene.id)?.sessionID == point?.sessionID else { return }
        appModel.lessonStore.clearResumePoint(for: scene.id)
    }

    private func check() {
        guard !correct, let selectedChoiceID else { return }
        correct = plan.isCorrect(choiceID: selectedChoiceID)
        let support: LearningSupport = usedHelp || (point?.revealedHintLevel ?? 0) > 0 ? .hinted : .independent
        let wasPreviouslyComplete = appModel.lessonStore.masteryRecord(for: scene.id)?.evidenceLog.contains {
            $0.type == .recallSuccess || $0.type == .reviewSuccess
        } == true
        appModel.lessonStore.recordLearningOutcome(subjectID: scene.id,
            activity: wasPreviouslyComplete ? .review : .recall, wasSuccessful: correct,
            support: support, mastery: wasPreviouslyComplete ? .remembered : .understood,
            promptType: challenge?.promptType ?? .openPrompt, detail: "Authored recognition choice",
            eventID: correct ? completionEventID : UUID(), sessionID: point?.sessionID)
        if correct {
            mutatePoint { $0.recallCompleted = true }
            feedback = challenge?.feedback.success ?? scene.recallPrompt.supportText
            LessonFeedback.fire(.success)
        } else {
            usedHelp = true
            mutatePoint { $0.revealedHintLevel += 1 }
            feedback = "Let's look again. " + plan.teachingText
        }
    }

    private func restore() {
        guard point == nil else { return }
        point = appModel.lessonStore.resumePoint(for: scene.id)?.forStoryEntry() ?? LessonResumePoint(sceneID: scene.id)
        completionEventID = point?.recallEventID ?? UUID()
        usedHelp = (point?.revealedHintLevel ?? 0) > 0
        currentPlaceIndex = places.firstIndex(where: { point?.solvedPlaceIDs.contains($0.id) != true }) ?? max(places.count - 1, 0)
        shuffledChoices = plan.choices.shuffled()
        // Persist success checkpoint before reward so interruption cannot require a second award.
        let durableSuccess = appModel.lessonStore.masteryRecord(for: scene.id)?.evidenceLog.contains {
            $0.eventID == point?.recallEventID && ($0.type == .recallSuccess || $0.type == .reviewSuccess)
        } == true
        correct = point?.recallCompleted == true || durableSuccess
        if correct && point?.recallCompleted != true { mutatePoint { $0.recallCompleted = true } }
        if correct && phase == .recall {
            feedback = challenge?.feedback.success ?? scene.recallPrompt.supportText
        }
        appModel.lessonStore.recordLearningOutcome(subjectID: scene.id, activity: .storyExposure,
            wasSuccessful: true, mastery: .witnessed, detail: "Story opened", sessionID: point?.sessionID)
        if let point { appModel.lessonStore.saveResumePoint(point) }
    }

    private func mutatePoint(_ change: (inout LessonResumePoint) -> Void) {
        // Child discovery controls save to the same checkpoint. Read the latest value
        // before a phase change so their exposure IDs cannot be overwritten by local state.
        var next = appModel.lessonStore.resumePoint(for: scene.id) ?? point ?? LessonResumePoint(sceneID: scene.id)
        change(&next)
        next.updatedAt = Date()
        point = next
        appModel.lessonStore.saveResumePoint(next)
    }

    private func advance(_ next: LessonResumePhase) {
        withAnimation(calm ? nil : GBMotion.standard) { mutatePoint { $0.phase = next; $0.preferredActivity = next == .recall ? .recall : nil } }
    }
}

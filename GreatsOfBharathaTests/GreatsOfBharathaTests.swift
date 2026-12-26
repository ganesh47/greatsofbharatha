import XCTest
@testable import Greats_Of_Bharatha

final class GreatsOfBharathaTests: XCTestCase {
    private var appModelSuites: [String] = []

    private func isolatedAppDefaults() -> UserDefaults {
        let suite = "GreatsOfBharatha.AppModelTests." + UUID().uuidString
        appModelSuites.append(suite)
        return UserDefaults(suiteName: suite)!
    }

    override func tearDown() {
        for suite in appModelSuites { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        appModelSuites = []
        super.tearDown()
    }

    func testSampleContentHasCanonicalSixSceneArc() {
        let model = AppModel(defaults: isolatedAppDefaults())
        XCTAssertEqual(model.content.scenes.map(\.id), [
            "scene-1-shivneri",
            "scene-2-torna-rajgad",
            "scene-3-pratapgad-turning-point",
            "scene-4-purandar-agra",
            "scene-5-rajgad-recovery",
            "scene-6-raigad-coronation",
        ])
        XCTAssertEqual(model.content.scenes.first?.title, "Shivneri, where Shivaji Maharaj's story begins")
        XCTAssertEqual(model.content.scenes.first?.recallPrompt.answer, "Shivneri Fort")
        XCTAssertEqual(model.content.activeHeroArc.timelineEvents.map(\.id), [
            "timeline-born-at-shivneri",
            "timeline-early-forts",
            "timeline-pratapgad-turning-point",
            "timeline-pressure-at-purandar",
            "timeline-agra-and-return",
            "timeline-comeback-and-rebuilding",
            "timeline-raigad-coronation",
        ])
        XCTAssertEqual(Set(model.content.corePlaces.map(\.id)), [
            "place-shivneri",
            "place-torna",
            "place-rajgad",
            "place-pratapgad",
            "place-raigad",
        ])
    }

    func testSampleContentChronicleAndReviewBlueprintCoverage() {
        let heroArc = SampleContent.shivajiHeroArc

        XCTAssertEqual(heroArc.chronicleEntries.count, 18)
        XCTAssertEqual(Set(heroArc.chronicleEntries.map(\.linkedSceneID)), Set(heroArc.scenes.map(\.id)))
        XCTAssertEqual(Set(heroArc.locationNodes.map(\.id)), [
            "place-shivneri",
            "place-torna",
            "place-rajgad",
            "place-pratapgad",
            "place-purandar",
            "place-agra",
            "place-raigad",
        ])
        XCTAssertEqual(Set(heroArc.reviewBlueprints.filter { $0.subjectType == .scene }.map(\.subjectID)), Set(heroArc.scenes.map(\.id)))
        XCTAssertTrue(heroArc.reviewBlueprints.contains { $0.subjectID == "timeline-agra-and-return" && $0.subjectType == .timeline })
        XCTAssertTrue(heroArc.reviewBlueprints.contains { $0.subjectID == "place-raigad" && $0.subjectType == .location })
    }

    func testLearnQuizResetPilotContentContract() {
        let pilot = SampleContent.shivajiLearnQuizResetPilot

        XCTAssertEqual(pilot.resetAnchorIssue, "#126")
        XCTAssertEqual(pilot.scenes.map(\.id), [
            "reset-scene-1-shivneri",
            "reset-scene-2-torna-rajgad",
            "reset-scene-3-pratapgad",
            "reset-scene-4-purandar-agra",
            "reset-scene-5-rajgad-recovery",
            "reset-scene-6-raigad-coronation",
        ])
        XCTAssertEqual(pilot.scenes.map(\.memoryHook), [
            "Birth Fort",
            "First Big Fort / Early Capital",
            "Turning Point",
            "Pressure Fort / Northern Court",
            "Comeback",
            "Coronation Capital",
        ])
        XCTAssertEqual(pilot.scenes.flatMap(\.quizItems).count, 6)
        XCTAssertGreaterThanOrEqual(pilot.scenes.flatMap(\.matchPairs).count, 6)
        XCTAssertEqual(pilot.timelineBuilder.orderedSceneIDs, pilot.scenes.map(\.id))
        XCTAssertEqual(pilot.endOfPilotReward.title, "Shivaji Journey So Far")
    }

    func testLearnQuizResetPilotHasTeachingHintsRewardsAndReviewSeeds() {
        let pilot = SampleContent.shivajiLearnQuizResetPilot

        for scene in pilot.scenes {
            XCTAssertFalse(scene.timeMarker.isEmpty)
            XCTAssertFalse(scene.actionVerb.isEmpty)
            XCTAssertFalse(scene.meaning.isEmpty)
            XCTAssertFalse(scene.placeAnchors.isEmpty)
            XCTAssertEqual(scene.quizItems.first?.hintLadder.count, 3)
            XCTAssertEqual(scene.chronicleReward.unlockedBySceneID, scene.id)
            XCTAssertFalse(scene.reviewSeeds.isEmpty)
        }

        let matchIDs = Set(pilot.scenes.flatMap(\.matchPairs).map(\.id))
        XCTAssertEqual(matchIDs.count, pilot.scenes.flatMap(\.matchPairs).count)
    }


    func testLearnQuizUIAdapterUsesResetPilotContractsAndEngines() {
        let scenes = LearnQuizPilotData.scenes
        let pilot = SampleContent.shivajiLearnQuizResetPilot

        XCTAssertEqual(scenes.map(\.id), SampleContent.shivajiVerticalSlice.scenes.map(\.id))
        XCTAssertEqual(scenes.first?.quiz.challenge.correctAnswers, pilot.scenes.first?.quizItems.first?.acceptedAnswers)
        XCTAssertEqual(scenes.flatMap(\.matchPairs).count, pilot.scenes.flatMap(\.matchPairs).filter { $0.kind == .placeToHook }.count)

        var matchState = ChronicleMatchState()
        let firstPair = scenes.flatMap(\.matchPairs)[0]
        matchState = ChronicleMatchEngine.select(tileID: firstPair.leftID, state: matchState, pairs: scenes.flatMap(\.matchPairs))
        matchState = ChronicleMatchEngine.select(tileID: firstPair.rightID, state: matchState, pairs: scenes.flatMap(\.matchPairs))
        XCTAssertTrue(matchState.completedPairIDs.contains(firstPair.id))
    }

    func testLessonStorePreviewsChronicleRewardsBeforeUnlockingThem() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        let store = ShivajiLessonStore(defaults: defaults)

        XCTAssertEqual(store.completedScenes, 0)
        XCTAssertEqual(store.nextSceneID, "scene-1-shivneri")
        XCTAssertFalse(store.isPreviewed(SampleContent.birthFortCard))
        XCTAssertFalse(store.isUnlocked(SampleContent.birthFortCard))

        let guidanceEntry = try XCTUnwrap(SampleContent.shivajiHeroArc.chronicleEntry(withID: "reward-jijabai-guidance-badge"))
        XCTAssertEqual(store.chronicleUnlockState(for: guidanceEntry), .silhouette)

        store.recordStoryExposure(for: "scene-1-shivneri")

        XCTAssertTrue(store.isPreviewed(SampleContent.birthFortCard))
        XCTAssertFalse(store.isUnlocked(SampleContent.birthFortCard))
        XCTAssertEqual(store.chronicleUnlockState(for: guidanceEntry), .silhouette)
        XCTAssertEqual(store.chronicleHeadline, "Your first keepsake is taking shape")

        store.markScene("scene-1-shivneri", mastery: .understood)

        XCTAssertEqual(store.completedScenes, 1)
        XCTAssertEqual(store.nextSceneID, "scene-2-torna-rajgad")
        XCTAssertTrue(store.isUnlocked(SampleContent.birthFortCard))
        XCTAssertEqual(store.chronicleUnlockState(for: guidanceEntry), .unlocked)
    }


    func testFailedRecallDoesNotCompleteSceneAdvanceOrUnlockRewards() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        let store = ShivajiLessonStore(defaults: defaults)
        let shivneriPlace = try XCTUnwrap(SampleContent.shivajiVerticalSlice.corePlaces.first { $0.id == "place-shivneri" })
        let guidanceEntry = try XCTUnwrap(SampleContent.shivajiHeroArc.chronicleEntry(withID: "reward-jijabai-guidance-badge"))

        store.recordStoryExposure(for: "scene-1-shivneri")
        store.recordRecallOutcome(
            subjectID: "scene-1-shivneri",
            promptType: .openPrompt,
            wasSuccessful: false,
            mastery: .remembered,
            detail: "Wrong answer should stay an attempt"
        )

        XCTAssertEqual(store.mastery(for: "scene-1-shivneri"), .witnessed)
        XCTAssertEqual(store.masteryRecord(for: "scene-1-shivneri")?.evidenceLog.last?.type, .recallAttempt)
        XCTAssertEqual(store.completedScenes, 0)
        XCTAssertEqual(store.nextSceneID, "scene-1-shivneri")
        XCTAssertFalse(store.isUnlocked(SampleContent.birthFortCard))
        XCTAssertEqual(store.chronicleUnlockState(for: guidanceEntry), .silhouette)
        XCTAssertNotEqual(store.progress(for: shivneriPlace), .reviewed)
        XCTAssertNotEqual(store.progress(for: shivneriPlace), .masteredLightly)
    }

    func testWrongChoiceRecallPreservesSupportiveFeedbackWithoutCompletionMastery() {
        let challenge = RecallChallenge(
            id: "scene-1-recall",
            promptType: .openPrompt,
            prompt: "Which fort is the birth place?",
            correctAnswers: ["Shivneri Fort"],
            hintLadder: [RecallHint(level: 1, title: "Anchor hint", body: "Think about the Birth Fort.")],
            feedback: RecallFeedback(success: "Yes.", recovery: "Almost. Try the birth fort clue."),
            masteryContribution: .remembered
        )

        let evaluation = LessonRecallEngine.submit(
            state: LessonRecallState(),
            challenge: challenge,
            typedAnswer: "",
            selectedChoiceTitle: "Rajgad Fort",
            successMastery: challenge.masteryContribution
        )

        XCTAssertFalse(evaluation.wasSuccessful)
        XCTAssertEqual(evaluation.masteryAwarded, .witnessed)
        XCTAssertEqual(evaluation.revealedHintLevel, 1)
        XCTAssertTrue(evaluation.feedbackText.contains("Try again"))
        XCTAssertTrue(evaluation.feedbackText.contains("Birth Fort"))
    }

    func testLessonStoreTracksEnrichedChronicleState() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        let store = ShivajiLessonStore(defaults: defaults)

        let guidanceEntry = try XCTUnwrap(SampleContent.shivajiHeroArc.chronicleEntry(withID: "reward-jijabai-guidance-badge"))

        store.markScene("scene-1-shivneri", mastery: .observedClosely)

        XCTAssertEqual(store.chronicleUnlockState(for: guidanceEntry), .enriched)
        XCTAssertEqual(store.unlockedChronicleCount, 3)
        XCTAssertEqual(store.enrichedChronicleCount, 2)
        XCTAssertEqual(store.chronicleHeadline, "Your Chronicle is deepening")
    }

    func testRecallEngineRevealsHintLadderBeforeRecognitionRescue() {
        let challenge = RecallChallenge(
            id: "scene-1-recall",
            promptType: .openPrompt,
            prompt: "Which fort is the birth place?",
            correctAnswers: ["Shivneri Fort"],
            hintLadder: [
                RecallHint(level: 1, title: "Anchor hint", body: "Think about the Birth Fort."),
                RecallHint(level: 2, title: "Place hint", body: "It is near Junnar."),
                RecallHint(level: 3, title: "Category hint", body: "It is a hill fort."),
            ],
            feedback: RecallFeedback(success: "Yes.", recovery: "Use recognition rescue."),
            masteryContribution: .remembered
        )

        var state = LessonRecallState()
        state = LessonRecallEngine.revealNextHint(from: state, challenge: challenge)
        XCTAssertEqual(state.revealedHintLevel, 1)
        XCTAssertFalse(state.recognitionRescueUnlocked)
        XCTAssertEqual(LessonRecallEngine.currentHint(for: state, challenge: challenge)?.title, "Anchor hint")

        state = LessonRecallEngine.revealNextHint(from: state, challenge: challenge)
        state = LessonRecallEngine.revealNextHint(from: state, challenge: challenge)
        XCTAssertEqual(state.revealedHintLevel, 3)
        XCTAssertFalse(state.recognitionRescueUnlocked)

        state = LessonRecallEngine.revealNextHint(from: state, challenge: challenge)
        XCTAssertTrue(state.recognitionRescueUnlocked)
        XCTAssertEqual(state.feedbackText, "Use recognition rescue.")
    }

    func testRecallEngineAwardsSuccessMasteryForTypedAnswer() {
        let challenge = RecallChallenge(
            id: "scene-2-recall",
            promptType: .openPrompt,
            prompt: "Which fort became an early capital?",
            correctAnswers: ["Rajgad"],
            hintLadder: [RecallHint(level: 1, title: "Meaning hint", body: "It came after Torna.")],
            feedback: RecallFeedback(success: "Yes. Rajgad became an early capital.", recovery: "Almost."),
            masteryContribution: .understood
        )

        let evaluation = LessonRecallEngine.submit(
            state: LessonRecallState(),
            challenge: challenge,
            typedAnswer: "Rajgad",
            selectedChoiceTitle: nil,
            successMastery: .observedClosely
        )

        XCTAssertTrue(evaluation.wasSuccessful)
        XCTAssertEqual(evaluation.masteryAwarded, .observedClosely)
        XCTAssertEqual(evaluation.feedbackText, "Yes. Rajgad became an early capital.")
    }

    func testStoreRecordRecallOutcomeAdvancesReviewSchedule() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        let store = ShivajiLessonStore(defaults: defaults)

        store.recordRecallOutcome(
            subjectID: "scene-1-shivneri",
            promptType: .openPrompt,
            wasSuccessful: true,
            mastery: .remembered,
            detail: "Test recall success"
        )

        XCTAssertEqual(store.mastery(for: "scene-1-shivneri"), .understood)
        let record = store.masteryRecord(for: "scene-1-shivneri")
        XCTAssertEqual(record?.successfulReviewCount, 1)
        XCTAssertEqual(record?.evidenceLog.last?.type, .recallSuccess)

        let dueReviews = store.dueReviews(referenceDate: .distantFuture)
        let schedule = dueReviews.first { $0.subjectID == "scene-1-shivneri" }
        XCTAssertNotNil(schedule)
        XCTAssertEqual(schedule?.intervalIndex, 1)
        XCTAssertEqual(schedule?.stabilityBand, .warming)
    }

    func testTimelineProgressAndUpcomingReviewsReflectStoredMastery() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        let store = ShivajiLessonStore(defaults: defaults)

        XCTAssertEqual(store.totalTimelineEvents, 7)
        XCTAssertEqual(store.unlockedTimelineCount, 0)
        XCTAssertEqual(store.timelineHeadline, "Unlock the first moment in order")
        XCTAssertEqual(store.dueReviewCount, 0)
        XCTAssertEqual(store.upcomingReviews(limit: 2).count, 0)

        store.markScene("scene-1-shivneri", mastery: .understood)
        XCTAssertEqual(store.unlockedTimelineCount, 1)
        XCTAssertEqual(store.masteredTimelineCount, 0)
        XCTAssertEqual(store.timelineHeadline, "Order is starting to stick")

        store.recordRecallOutcome(
            subjectID: "scene-1-shivneri",
            promptType: .openPrompt,
            wasSuccessful: true,
            mastery: .placed,
            detail: "Strengthen first scene"
        )

        XCTAssertEqual(store.masteredTimelineCount, 0)
        store.recordLearningOutcome(subjectID: "timeline-born-at-shivneri", subjectType: .timeline,
                                    activity: .timelinePlacement, wasSuccessful: true)
        XCTAssertEqual(store.masteredTimelineCount, 1)
        XCTAssertEqual(store.timelineHeadline, "Your timeline confidence is growing")
    }

    func testParentProgressHelpersReflectRetrievalState() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        let store = ShivajiLessonStore(defaults: defaults)

        XCTAssertEqual(store.totalCorePlaces, 5)
        XCTAssertEqual(store.masteredPlaceCount, 0)
        XCTAssertEqual(store.parentProgressHeadline, "The learning journey is ready to begin")
        XCTAssertTrue(store.retrievalExplanation.contains("gentle recall"))

        store.markScene("scene-1-shivneri", mastery: .understood)
        store.recordRecallOutcome(
            subjectID: "place-shivneri",
            subjectType: .location,
            promptType: .mapPlacement,
            wasSuccessful: true,
            mastery: .placed,
            detail: "Place mastered"
        )

        XCTAssertEqual(store.masteredPlaceCount, 1)
        XCTAssertEqual(store.parentProgressHeadline, "A keepsake was earned through a recall activity")
    }

    func testAppModelExposesParentSettingsHooks() {
        let model = AppModel(defaults: isolatedAppDefaults())
        XCTAssertTrue(model.parentSettings.assistModeEnabled)
        XCTAssertTrue(model.parentSettings.narrationEnabled)
        XCTAssertTrue(model.parentSettings.calmTransitionsEnabled)

        model.parentSettings.narrationEnabled = false
        XCTAssertFalse(model.parentSettings.narrationEnabled)
    }

    @MainActor
    func testStoppingPendingNarrationAndChangingCardsCancelPlayback() async {
        let narrator = GBNarrator()
        narrator.speak(id: "one", text: "First card")
        XCTAssertEqual(narrator.activeCardID, "one")
        narrator.togglePlayback()
        XCTAssertTrue(narrator.isPaused)
        narrator.setCurrent(id: "two", text: "Second card")
        XCTAssertNil(narrator.activeCardID)
        XCTAssertFalse(narrator.isPaused)
        narrator.repeatLast()
        XCTAssertEqual(narrator.activeCardID, "two")
        narrator.stop()
        await Task.yield()
        XCTAssertNil(narrator.activeCardID)
        XCTAssertNil(narrator.statusMessage)
    }

    func testNarratorUsesLocalPlaybackSpeechWithFallbackMessage() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let repoRoot = testFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let narratorURL = repoRoot
            .appendingPathComponent("GreatsOfBharatha/Shared/Audio/GBNarrator.swift")
        let source = try String(contentsOf: narratorURL, encoding: .utf8)

        XCTAssertTrue(source.contains("AVSpeechSynthesizer()"))
        XCTAssertTrue(source.contains("AVAudioSession.sharedInstance()"))
        XCTAssertTrue(source.contains("setCategory(.playback, mode: .spokenAudio"))
        XCTAssertTrue(source.contains("Narration is unavailable. Check volume and try again."))
        XCTAssertFalse(source.localizedCaseInsensitiveContains("http"))
    }

    func testCorePlacesExposeMapExplorerCoordinatesAndAppleMapsLinks() throws {
        for place in SampleContent.shivajiVerticalSlice.corePlaces {
            let latitude = try XCTUnwrap(place.latitude)
            let longitude = try XCTUnwrap(place.longitude)
            let coordinate = try XCTUnwrap(place.coordinate)
            XCTAssertEqual(coordinate.latitude, latitude, accuracy: 0.0001)
            XCTAssertEqual(coordinate.longitude, longitude, accuracy: 0.0001)
            XCTAssertTrue(place.canOpenInAppleMaps)

            let url = try XCTUnwrap(place.appleMapsURL)
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            let queryItems = components.queryItems ?? []

            XCTAssertEqual(components.host, "maps.apple.com")
            XCTAssertEqual(queryItems.first(where: { $0.name == "ll" })?.value, "\(latitude),\(longitude)")
            XCTAssertEqual(queryItems.first(where: { $0.name == "q" })?.value, place.name)

            let item = try XCTUnwrap(place.appleMapsHandoff.makeMapItem())
            XCTAssertEqual(item.name, place.appleMapsDisplayName)
            XCTAssertEqual(item.placemark.coordinate.latitude, latitude, accuracy: 0.0001)
            XCTAssertEqual(item.placemark.coordinate.longitude, longitude, accuracy: 0.0001)
        }
    }

    func testAppleMapsHandoffIsHiddenWhenCoordinatesAreMissing() {
        let place = Place(
            id: "place-unknown",
            name: "Unmapped Historical Place",
            memoryHook: "Hidden map",
            primaryEvent: "Coordinate not confirmed yet",
            whyItMatters: "Avoid broken map handoffs",
            regionLabel: "Unknown region",
            latitude: nil,
            longitude: nil,
            progress: .readyToLearn,
            isCoreReleasePlace: false
        )

        XCTAssertNil(place.coordinate)
        XCTAssertFalse(place.canOpenInAppleMaps)
        XCTAssertNil(place.appleMapsURL)
        XCTAssertNil(place.appleMapsHandoff.makeMapItem())
    }

    func testCorePlacesProduceStableExplorerViewport() throws {
        let corePlaces = SampleContent.shivajiVerticalSlice.corePlaces
        let focusPlace = try XCTUnwrap(corePlaces.first(where: { $0.id == "place-raigad" }))
        let viewport = Place.explorerViewport(for: focusPlace, nearbyPlaces: corePlaces)

        XCTAssertGreaterThan(viewport.latitudeDelta, 0)
        XCTAssertGreaterThan(viewport.longitudeDelta, 0)
        XCTAssertGreaterThanOrEqual(viewport.latitudeDelta, 0.4)
        XCTAssertGreaterThanOrEqual(viewport.longitudeDelta, 0.4)
        let focusLatitude = try XCTUnwrap(focusPlace.latitude)
        let focusLongitude = try XCTUnwrap(focusPlace.longitude)
        XCTAssertLessThanOrEqual(abs(viewport.centerLatitude - focusLatitude), viewport.latitudeDelta)
        XCTAssertLessThanOrEqual(abs(viewport.centerLongitude - focusLongitude), viewport.longitudeDelta)
    }

    func testDefaultLessonRecallAcceptsOnlyTheAuthoredChoiceIdentity() throws {
        for scene in SampleContent.shivajiVerticalSlice.scenes {
            let plan = SampleContent.learningPlan(for: scene)
            let correct = try XCTUnwrap(plan.correctChoice)
            XCTAssertTrue(plan.isCorrect(choiceID: correct.id))
            XCTAssertFalse(plan.isCorrect(choiceID: "unrecognized-choice"))
            for distractor in plan.choices where !distractor.isCorrect {
                XCTAssertFalse(plan.isCorrect(choiceID: distractor.id))
            }
        }
    }

}

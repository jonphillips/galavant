import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantSchema
import Testing

@Suite(.dependencies { $0.date = .constant(Date(timeIntervalSince1970: 1)) })
struct SeedReturnTests {
  @Test func decodesTheDenmarkFixtureWithoutDroppingItsNarrativeOrDecisions() throws {
    let fixture = try #require(Bundle.module.url(forResource: "seed-denmark", withExtension: "txt"))
    let text = try String(contentsOf: fixture, encoding: .utf8)
    let seed = try SeedReturn.decode(text)

    #expect(seed.narrative.contains("Why 3 + 3 instead of 2 + 2 + 2"))
    #expect(seed.trip.lengthDays == 13)
    #expect(seed.trip.year == 2027)
    #expect(seed.bases.map(\.checkInDay) == [1, 4, 7])
    #expect(seed.bases.map(\.checkOutDay) == [4, 7, 13])
    #expect(seed.places.count == 37)
    #expect(seed.places.filter { $0.verdict == .core }.count == 4)
    #expect(seed.places.filter { $0.verdict == .deferred }.count == 16)
    #expect(seed.places.first(where: { $0.candidate.name == "Spodsbjerg–Tårs ferry" })?.candidate.bookAhead == true)
    #expect(seed.warnings.isEmpty)
  }

  @Test func reportsInvalidBasesAndAcceptsNumberDayReferenceAndUnknownVerdict() throws {
    let seed = try SeedReturn.decode("""
      Notes
      GV-SEED
      {"bases":[{"name":"Bad","check_in_day":0,"check_out_day":1}],"places":[{"name":"Train","day_ref":4,"verdict":"maybe"}]}
      """)
    #expect(seed.bases.isEmpty)
    #expect(seed.warnings.count == 1)
    #expect(seed.places.first?.candidate.dayRef == "4")
    #expect(seed.places.first?.verdict == .unrecognized("maybe"))
  }

  @Test func seedPlaceKeepsValidBookingWindowAndDropsMalformedOne() throws {
    let seed = try SeedReturn.decode(#"""
      GV-SEED
      {"places":[{"name":"Good","booking_window":{"kind":"monthly","day_of_month":1,"months_ahead":1,"source_url":"https://example.com","quote":"The first"}},{"name":"Kept","booking_window":{"kind":"monthly","source_url":"https://example.com","quote":"bad"}}]}
      """#)
    #expect(seed.places[0].candidate.bookingWindow?.rule == .monthly(dayOfMonth: 1, monthsAhead: 1, releaseTime: nil))
    #expect(seed.places[1].candidate.name == "Kept")
    #expect(seed.places[1].candidate.bookingWindow == nil)
  }

  @Test func seedPlaceDecodesSameDayMonthsAheadBookingWindow() throws {
    let seed = try SeedReturn.decode(#"""
      GV-SEED
      {"places":[{"name":"Restaurant","booking_window":{"kind":"same_day_months_ahead","months_ahead":2,"release_time":"09:00","source_url":"https://example.com","quote":"Two months to the day"}}]}
      """#)
    #expect(seed.places.first?.candidate.bookingWindow?.rule ==
      .sameDayMonthsAhead(2, releaseTime: LocalTime(hour: 9, minute: 0)))
  }

  @Test func fallsBackToSummaryAndFailsLoudlyForIncompleteSeeds() throws {
    let seed = try SeedReturn.decode("GV-SEED\n{\"summary\":\"A useful summary\",\"places\":[{}]}")
    #expect(seed.narrative == "A useful summary")
    #expect(throws: SeedReturnDecodeError.emptySeed) { try SeedReturn.decode("{}") }
    #expect(throws: SeedReturnDecodeError.missingJSONObject) { try SeedReturn.decode("GV-SEED\nNo JSON") }
    #expect(throws: SeedReturnDecodeError.malformedJSON) { try SeedReturn.decode("GV-SEED\n{bad}") }
    #expect(throws: SeedReturnDecodeError.emptySeed) { try SeedReturn.decode("GV-SEED\n{}") }
    let tripSummary = try SeedReturn.decode("GV-SEED\n{\"trip\":{\"summary\":\"Trip fallback\"},\"places\":[{}]}")
    #expect(tripSummary.narrative == "Trip fallback")
  }

  @Test func acceptsMissingMarkerAndClassifiesReturns() throws {
    let json = "{\"summary\":\"Summary\",\"places\":[{}]}"
    let bare = try SeedReturn.decode(json)
    #expect(bare.narrative == "Summary")
    #expect(bare.warnings == ["No GV-SEED line — imported the JSON anyway."])
    #expect(try SeedReturn.decode("Some notes\n" + json).narrative == "Some notes")
    #expect(try SeedReturn.decode("```json\n" + json + "\n```").narrative == "Summary")
    #expect(throws: SeedReturnDecodeError.malformedJSON) { try SeedReturn.decode("{bad}") }
    #expect(throws: SeedReturnDecodeError.missingJSONObject) { try SeedReturn.decode("No JSON") }
    #expect(HandoffReturnKind.classify("GV-SEED\n[]") == .seedTrip)
    #expect(HandoffReturnKind.classify(json) == .seedTrip)
    #expect(HandoffReturnKind.classify("{\"bases\":[]}") == .seedTrip)
    #expect(HandoffReturnKind.classify("[{\"places\":[]}]") == .candidatePlaces)
    #expect(HandoffReturnKind.classify("Plain prose") == .candidatePlaces)
  }

  @Test func malformedSeedDoesNotDecodeAnInnerObjectAsTheRoot() {
    let text = """
      GV-SEED
      {"bases":[{"name":"Inn","check_in_day":1,"check_out_day":2}],"places":[{"name":"Museum","why":"the "best" one"}]}
      """
    #expect(throws: SeedReturnDecodeError.malformedJSON) { try SeedReturn.decode(text) }
  }

  @Test func classifiesProseAndCurlyQuotedSeedsWithoutMistakingBracketsForArrays() {
    let seed = "{\"bases\":[],\"places\":[{}]}"
    #expect(HandoffReturnKind.classify("Here is the seed [from our chat]: " + seed) == .seedTrip)
    #expect(HandoffReturnKind.classify("Per [the guide](https://x.y): " + seed) == .seedTrip)
    #expect(HandoffReturnKind.classify("{“bases”:[],“places”:[{}]}") == .seedTrip)
    #expect(HandoffReturnKind.classify("Try these [top picks]: [{\"name\":\"A\"}]") == .candidatePlaces)
    #expect(HandoffReturnKind.classify("[{\"places\":[]}]") == .candidatePlaces)
  }

  @Test func preservesTypographicQuotesInsideValidJSON() throws {
    let json = """
      {"summary":"The “northern” loop", "bases":[{"name":"Aarhus","check_in_day":1,"check_out_day":2}],
       "places":[{"name":"ARoS","why":"the “best” museum"},{"name":"Second"}]}
      """
    #expect(HandoffReturnKind.classify(json) == .seedTrip)
    #expect(HandoffReturnKind.classify("- [ ] check dates\n" + json) == .seedTrip)
    for text in [json, "GV-SEED\n" + json] {
      let seed = try SeedReturn.decode(text)
      #expect(seed.bases.map(\.name) == ["Aarhus"])
      #expect(seed.places.map(\.candidate.name) == ["ARoS", "Second"])
      #expect(seed.places.first?.candidate.why == "the “best” museum")
    }
    let curly = "{“places”:[{“name”:“First”}]}"
    #expect(HandoffReturnKind.classify(curly) == .seedTrip)
    #expect(try SeedReturn.decode(curly).places.first?.candidate.name == "First")
    #expect(HandoffReturnKind.classify("{\"summary\":\"Try the “northern” loop.\",\"recommendations\":[{\"name\":\"Plose\"}]}") == .candidatePlaces)
    #expect(throws: SeedReturnDecodeError.malformedJSON) { try SeedReturn.decode("{bad}") }
  }

  @Test func acceptsWhitespaceAroundSeedMarker() throws {
    for marker in ["GV-SEED ", "  GV-SEED"] {
      let text = "Notes\n" + marker + "\n{\"places\":[{}]}"
      let seed = try SeedReturn.decode(text)
      #expect(seed.narrative == "Notes")
      #expect(seed.warnings.isEmpty)
      #expect(HandoffReturnKind.classify("Notes\n" + marker + "\n[]") == .seedTrip)
    }
  }

  @Test func keepsCRLFPastesAndWarnsForNonObjectArrayElements() throws {
    let seed = try SeedReturn.decode(
      "Notes\r\nGV-SEED\r\n{\"bases\":[{\"name\":\"Base\",\"check_in_day\":1,\"check_out_day\":2},7],\"places\":[{\"name\":\"Place\"},false]}"
    )
    #expect(seed.narrative == "Notes")
    #expect(seed.bases.count == 1)
    #expect(seed.places.count == 1)
    #expect(seed.warnings == ["Base 2 was omitted: not an object.", "Place 2 was omitted: not an object."])
  }

  @Test func rejectsPresentBaseOrPlaceKeysThatAreNotArrays() {
    #expect(throws: SeedReturnDecodeError.malformedJSON) {
      try SeedReturn.decode("GV-SEED\n{\"bases\":{},\"places\":[{}]}")
    }
    #expect(throws: SeedReturnDecodeError.malformedJSON) {
      try SeedReturn.decode("GV-SEED\n{\"bases\":[{}],\"places\":null}")
    }
  }

  @Test func normalizesSeedKindSynonymsAndUnrecognizedKindsStayNil() {
    #expect(IdeaKind(seedKind: "hotel") == .stay)
    #expect(IdeaKind(seedKind: "restaurant") == .food)
    #expect(IdeaKind(seedKind: "walk") == .outdoorTrail)
    #expect(IdeaKind(seedKind: "Ferry") == .transit)
    #expect(IdeaKind(seedKind: "something else") == nil)
  }
}

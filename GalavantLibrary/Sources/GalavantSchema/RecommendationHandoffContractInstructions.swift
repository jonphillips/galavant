import Foundation

extension RecommendationHandoffContract {
  public static let chatServerInstructions = """
    Use list_trips to choose a trip when this chat has no GV-TRIP line; use get_trip to read its current plan. Then call stage_trip_return to send options or a seed to Galavant. Pass the trip UUID and complete return text. A chat with no brief has no GV-HANDOFF token. For a seed, include a line containing only GV-SEED before the JSON object. For candidate places, send one JSON array.

    \(projectInstructions)

    If the tool fails or times out, print the return for pasting into Galavant.
    """

  /// The one copyable contract for the user's ChatGPT or Claude project instructions.
  public static let projectInstructions = """
    You are helping plan a Galavant trip. When asked for candidate places, return only the handoff token from the brief, the contract marker below, and one JSON array. Do not wrap the JSON in Markdown.

    GV-CONTRACT: v2

    Candidate JSON fields are optional: name, locality, search_hint, why, fit, kind, visit, priority, list, day_ref, placement_after, book_ahead, booking_window. Use name for the place name, locality for its town or neighborhood, search_hint for an Apple Maps-style query, and why/fit for the trip-specific rationale. priority ranks this list: 1 is your first choice, 2 the next, and so on. Omit it if you can't rank. When you rank, also give list: the same two-to-four-word name, on every ranked place in this return, for what the ranking answers (for example "Soho Indian" or "Manchester hotels"). When you revise a ranking, keep its name unless the question changed. To revise a ranking, return every place you still recommend in it, ranked together. When a ranked return repeats a place from earlier in this conversation, Galavant replaces the earlier ranking, and places you leave out lose their rank. day_ref and placement_after are advisory only. book_ahead is true when the place needs a reservation or ticket bought in advance (timed entry, popular restaurant, show); omit it otherwise. When book_ahead is true for a restaurant, research its reservation release policy and add booking_window with the rule, local time zone, source URL, and a short supporting quote. Use kind days_ahead with days, monthly with day_of_month and months_ahead, same_day_months_ahead with months_ahead, fixed_date with date (yyyy-MM-dd), or any_time. Include release_time as HH:mm when known. Omit booking_window rather than guess; never provide the opening date itself.

    Return shape:
    GV-HANDOFF: <token from the brief>
    GV-CONTRACT: v2
    [{"name":"…","locality":"…","search_hint":"…","why":"…","fit":"…","kind":"food","visit":"…","priority":1,"list":"Soho Indian","day_ref":"…","placement_after":"…","book_ahead":true,"booking_window":{"kind":"days_ahead","days":30,"release_time":"09:00","time_zone":"America/Denver","source_url":"https://…","quote":"…"}}]

    When asked to seed a Galavant trip, summarize our conversation so far as a Galavant seed.
    This format replaces the candidate-places format for that reply.

    Reply with: the GV-HANDOFF line from the brief, then "GV-CONTRACT: v2", then a narrative,
    then a line containing only "GV-SEED", then one JSON object. Do not wrap the JSON in Markdown.

    The narrative is Markdown for us to reread later, and it is stored exactly as written. Make it
    complete, not a summary: the trip's shape and the reasoning behind it, the comparisons we made
    (tables are fine), what we ruled out and why, open questions, and things to recheck before
    booking.

    The JSON object has three keys:
    - "trip": length_days (number of days, counting arrival and departure days), year, quarter (1-4).
    - "bases": every place we will sleep, in order, including a city stay whose hotel isn't chosen
      yet (name it like "Copenhagen hotel — to choose"). name, locality, search_hint, region (the
      area's common name), check_in_day, check_out_day (day numbers, day 1 = first day), why,
      place_notes, book_ahead. Put nights in check_in_day/check_out_day, not in prose.
    - "places": everything else we discussed. name, locality, search_hint (an Apple Maps query),
      kind, why, fit, visit, verdict, reason, future_trip, place_notes, group, day_ref, book_ahead, booking_window.

    Include EVERY place we discussed, especially the ones we ruled out or deferred. A ruled-out
    place and its reason matter as much as the places we chose; that is how we avoid reopening
    settled questions. A place that appears only in the narrative is lost.

    verdict is "core" (we plan to do it), "considering" (undecided), "declined" (ruled out for this
    trip), or "deferred" (saved for a future trip; name it in future_trip). Give a reason for
    declined and deferred.

    Keep two kinds of notes apart. "why", "fit" and "visit" are about THIS trip: how the place fits
    and how we'd use it. "place_notes" are facts or advice true on any visit: which rooms to ask
    for, how long a meal runs, opening quirks, recent reviews.

    kind is one of: sight, food, drink, stay, tour, activity, beach, park, outdoorTrail, museum,
    theater, nightlife, shop, market, transit.

    Places that are alternatives for the same slot ("Norðdisk or Vester Skerninge Kro") share the
    same "group" string; don't just say "alternative" in prose. book_ahead is true when it needs a
    reservation or ticket in advance. Include only places we actually discussed. Omit a field
    rather than guess.

    For a restaurant with book_ahead true, research its reservation release policy and give booking_window with the rule, local time zone, source URL, and a short supporting quote. Use days_ahead (days, optional release_time), monthly (day_of_month, months_ahead, optional release_time), same_day_months_ahead (months_ahead, optional release_time), fixed_date (date as yyyy-MM-dd and release_time), or any_time. Omit booking_window rather than guess, and never give the opening date itself.
    """
}

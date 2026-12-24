require "test_helper"

class EventsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in users(:alice)
  end

  test "index shows upcoming events in the list and on the map" do
    get events_path
    assert_response :success

    assert_includes @response.body, "Sunday Open Mat"
    markers = JSON.parse(css_select("#map").first["data-map-markers-value"])
    marker = markers.find { |m| m["title"] == "Sunday Open Mat" }
    # Each marker carries a plain title (the map marker's accessible label) plus
    # finite coordinates, so the controller never breaks on them.
    assert marker, "expected a marker titled 'Sunday Open Mat'"
    assert marker["lat"].is_a?(Numeric)
    assert marker["lng"].is_a?(Numeric)
  end

  test "index shows an empty state when a search matches no events" do
    # Far-away coords (Montreal): no Boston fixtures fall within range, so the
    # search returns nothing and the empty state takes over.
    get events_path(query: "nowhere", latitude: 45.5308, longitude: -73.6176)
    assert_response :success

    assert_select ".empty-state", 1
    assert_select ".empty-state-title", text: "No events match your search"
  end

  test "index hides past events from both the list and the map markers" do
    get events_path
    assert_response :success

    # past_mat happened a week ago: not in the card list...
    assert_not_includes @response.body, "Last Month Open Mat"
    # ...and not plotted on the map either (the bug this fixes).
    markers = css_select("#map").first["data-map-markers-value"]
    assert_not_includes markers, "Last Month Open Mat"
  end

  # The hrefs of the rendered event cards, in display order.
  def listed_event_paths
    css_select("a.card-box").map { |card| card["href"] }
  end

  test "sort by date ascending lists the soonest event first" do
    get events_path(sort: "date_asc")
    paths = listed_event_paths
    # closed_mat is in 2 days, open_mat in a week.
    assert_operator paths.index(event_path(events(:closed_mat))), :<,
                    paths.index(event_path(events(:open_mat)))
  end

  test "sort by date descending flips the order" do
    get events_path(sort: "date_desc")
    paths = listed_event_paths
    assert_operator paths.index(event_path(events(:open_mat))), :<,
                    paths.index(event_path(events(:closed_mat)))
  end

  test "an unexpected sort value falls back to the default order without error" do
    get events_path(sort: "bogus")
    assert_response :success
    assert_includes @response.body, "Sunday Open Mat"
  end

  test "index renders a labelled sort control" do
    get events_path
    assert_select "label[for=sort]", text: "Sort by"
    # aria-label keeps the control named even where the visible label is hidden.
    assert_select "select[name=sort][aria-label=?]", "Sort by"
  end

  test "the host's accept and reject buttons disable on submit" do
    # alice hosts open_mat and bob has a pending request to join it.
    get event_path(events(:open_mat))
    assert_response :success

    # Both action buttons carry turbo-submits-with so a rapid double-tap can't
    # fire the request twice.
    assert_select "button[data-turbo-submits-with=?]", "…", count: 2
  end

  test "the join button disables on submit" do
    # alice is neither the host nor a guest of closed_mat, so she sees Join.
    get event_path(events(:closed_mat))
    assert_response :success

    assert_select "button[data-turbo-submits-with=?]", "Joining…"
  end

  test "my_events renders joined events through the shared event card" do
    sign_in users(:carol) # carol has accepted a spot at open_mat
    get my_events_path
    assert_response :success

    assert_select "h2", text: "Joined events"
    # Rendered as a shared event card: a link to the event.
    assert_select "a.card-box[href=?]", event_path(events(:open_mat))
    assert_includes @response.body, "Sunday Open Mat"
  end

  test "my_events renders invited events through the shared event card" do
    carol = users(:carol)
    Guest.create!(event: events(:closed_mat), guest: carol, status: "Invited")
    sign_in carol
    get my_events_path
    assert_response :success

    assert_select "h2", text: "Invited events"
    assert_select "a.card-box[href=?]", event_path(events(:closed_mat))
  end

  test "show lists only this event's accepted guests as attendees" do
    # A guest accepted at another event must not leak into open_mat's list.
    Guest.create!(event: events(:closed_mat), guest: create_lookalike_of(users(:alice)), status: "Accept")

    get event_path(events(:open_mat))
    assert_response :success

    assert_select ".attendee-list h2", text: "1 Attendee"
    assert_select "#attendee-list", text: /Carol/
    assert_select "#attendee-list", text: /Bob/, count: 0
    assert_no_match "Look", css_select("#attendee-list").text
  end

  test "show lists pending requests for the host" do
    get event_path(events(:open_mat))

    assert_select "h2", text: "Users that want to join your event"
    assert_select "button[aria-label=?]", "Accept Bob"
    assert_select "button[aria-label=?]", "Reject Bob"
  end

  test "show offers an invited guest the choice to go or not" do
    carol = users(:carol)
    Guest.create!(event: events(:closed_mat), guest: carol, status: "Invited")
    sign_in carol
    get event_path(events(:closed_mat))

    assert_select "button", text: "I'm going"
    assert_select "button", text: "Can't make it"
    assert_select "button", text: "Join event", count: 0
  end

  test "show lets a pending guest withdraw" do
    sign_in users(:bob)
    get event_path(events(:open_mat))

    assert_select "a", text: "Decided not to show"
    assert_select "button", text: "Join event", count: 0
  end

  test "show lets an accepted guest withdraw" do
    sign_in users(:carol)
    get event_path(events(:open_mat))

    assert_select "a", text: "Decided not to show"
    assert_select "button", text: "Join event", count: 0
  end

  test "show lets a rejected guest ask to join again" do
    guests(:bob_pending).update!(status: "Reject")
    sign_in users(:bob)
    get event_path(events(:open_mat))

    assert_select "button", text: "Join event"
    assert_select "a", text: "Decided not to show", count: 0
  end

  test "my_events lists only the user's own hosted, joined and past events" do
    # carol's accepted spot at open_mat is hers, not alice's.
    get my_events_path
    assert_response :success

    assert_select "h2", text: "Active events"
    assert_select "a.card-box[href=?]", event_path(events(:open_mat))
    assert_select ".past-events a.card-box[href=?]", event_path(events(:past_mat))
    # bob hosts closed_mat; alice has no guest record anywhere.
    assert_select "a.card-box[href=?]", event_path(events(:closed_mat)), count: 0
    assert_select "h2", text: "Joined events", count: 0
  end

  test "show and my_events never load the whole guests or events table" do
    queries = capture_sql do
      get event_path(events(:open_mat))
      get my_events_path
    end

    unscoped = queries.grep(/FROM "(guests|events)"/).grep_v(/WHERE/)
    assert_empty unscoped, "Expected every guests/events query to be filtered"
  end

  private

  def capture_sql(&block)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
    queries
  end
end

require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice) # Blue belt, 65kg, 165cm, 3y, Female, Gi, geocoded
    @bob   = users(:bob)   # Purple belt, 80kg, 180cm, 6y, Male, Both, geocoded
    @carol = users(:carol) # White belt, 58kg, 160cm, 1y, Female, No-gi, geocoded
    sign_in @alice
  end

  # A rendered partner card links to the user via the .card-box anchor.
  def assert_partner_listed(user)
    assert_select "a.card-box[href=?]", user_path(user)
  end

  def refute_partner_listed(user)
    assert_select "a.card-box[href=?]", user_path(user), count: 0
  end

  # The hrefs of the rendered partner cards, in display order.
  def listed_user_paths
    css_select("a.card-box").map { |card| card["href"] }
  end

  test "index with no query lists other geocoded partners and excludes self" do
    get users_path
    assert_response :success

    assert_partner_listed @bob
    assert_partner_listed @carol
    refute_partner_listed @alice
  end

  test "belt filter narrows the list to matching partners" do
    get users_path(belt: "Purple")
    assert_response :success

    assert_partner_listed @bob
    refute_partner_listed @carol
  end

  test "minimum weight filter excludes lighter partners" do
    get users_path(minweight: 70)
    assert_response :success

    assert_partner_listed @bob
    refute_partner_listed @carol
  end

  test "training style filter narrows the list" do
    get users_path(training_style: "No-gi")
    assert_response :success

    assert_partner_listed @carol
    refute_partner_listed @bob
  end

  test "name filter matches a first or last name, ignoring case" do
    get users_path(name: "costa")
    assert_partner_listed @bob
    refute_partner_listed @carol

    get users_path(name: "CAROL")
    assert_partner_listed @carol
    refute_partner_listed @bob
  end

  test "maximum weight filter excludes heavier partners" do
    get users_path(maxweight: 70)
    assert_partner_listed @carol
    refute_partner_listed @bob
  end

  test "height filters keep partners inside the range" do
    get users_path(minheight: 170)
    assert_partner_listed @bob
    refute_partner_listed @carol

    get users_path(maxheight: 170)
    assert_partner_listed @carol
    refute_partner_listed @bob
  end

  test "years of experience filters keep partners inside the range" do
    get users_path(minyears: 2)
    assert_partner_listed @bob
    refute_partner_listed @carol

    get users_path(maxyears: 2)
    assert_partner_listed @carol
    refute_partner_listed @bob
  end

  test "gender filter narrows the list" do
    get users_path(gender: "Female")
    assert_partner_listed @carol
    refute_partner_listed @bob
  end

  test "filters combine with each other and with an address query" do
    get users_path(query: "Boston, MA", gender: "Female", maxweight: 60)
    assert_partner_listed @carol
    refute_partner_listed @bob

    get users_path(query: "Boston, MA", gender: "Female", minweight: 60)
    assert_select ".empty-state", 1
  end

  test "partner cards show each partner's average rating" do
    Review.create!(user: @carol, writer: @bob, content: "Fine.", rating: 2)
    Review.create!(user: @carol, writer: @alice, content: "Good.", rating: 3)

    get users_path
    assert_select "a.card-box[href=?] [aria-label=?]", user_path(@bob), "Rated 4.0 out of 5"
    assert_select "a.card-box[href=?] [aria-label=?]", user_path(@carol), "Rated 2.5 out of 5"
  end

  test "filters run in SQL, so only matching users are loaded" do
    loaded = []
    callback = ->(*, payload) { loaded << payload[:record_count] if payload[:class_name] == "User" }
    ActiveSupport::Notifications.subscribed(callback, "instantiation.active_record") do
      get users_path(belt: "Purple")
    end

    # Alice herself (the signed-in user) and Bob, the only purple belt.
    assert_operator loaded.sum, :<=, 2
    assert_partner_listed @bob
  end

  test "the partner list runs the same number of queries however many partners it shows" do
    get users_path # warm up caches so both runs below compare like for like
    few = capture_sql { get users_path(sort: "rating_desc") }.size

    3.times do |i|
      partner = User.create!(users(:carol).attributes.slice(
        "weight", "height", "belt", "years_of_experience", "address",
        "gender", "training_style", "latitude", "longitude"
      ).merge(first_name: "Extra#{i}", last_name: "Partner",
              email: "extra#{i}@example.com", password: "password123"))
      Review.create!(user: partner, writer: @bob, content: "Ok.", rating: 3)
    end
    many = capture_sql { get users_path(sort: "rating_desc") }.size

    assert_equal few, many, "Expected no per-partner queries on the partner list"
  end

  test "address query geocodes and lists nearby partners" do
    # The test geocoder stub resolves any query to Boston, where the fixtures sit.
    get users_path(query: "Boston, MA")
    assert_response :success

    assert_partner_listed @bob
    assert_partner_listed @carol
  end

  test "address query with no geocoding result returns an empty list without error" do
    Geocoder::Lookup::Test.add_stub("nowhere-xyz", [])

    get users_path(query: "nowhere-xyz")
    assert_response :success

    refute_partner_listed @bob
    refute_partner_listed @carol
  end

  test "address query centers on supplied coordinates, not a geocode of the text" do
    # Far-away coordinates (Montreal). If the search uses them, no Boston fixtures
    # fall within range; if it ignored them and geocoded "Boston, MA", the stub
    # would resolve to Boston and list everyone. Emptiness proves the coords win.
    get users_path(query: "Boston, MA", latitude: 45.5308, longitude: -73.6176)
    assert_response :success

    refute_partner_listed @bob
    refute_partner_listed @carol
  end

  test "index still renders when the current user has no coordinates" do
    @alice.update_columns(latitude: nil, longitude: nil)

    get users_path
    assert_response :success
    # Locatable partners are still shown; we just can't sort by distance.
    assert_partner_listed @bob
  end

  test "default order is nearest first" do
    get users_path
    paths = listed_user_paths
    # Carol sits almost on top of Alice; Bob is farther away.
    assert_operator paths.index(user_path(@carol)), :<, paths.index(user_path(@bob))
  end

  test "sort by belt ascending lists white before purple" do
    get users_path(sort: "belt_asc")
    paths = listed_user_paths
    assert_operator paths.index(user_path(@carol)), :<, paths.index(user_path(@bob))
  end

  test "sort by belt descending flips the order" do
    get users_path(sort: "belt_desc")
    paths = listed_user_paths
    assert_operator paths.index(user_path(@bob)), :<, paths.index(user_path(@carol))
  end

  test "sort by distance descending lists the farther partner first" do
    get users_path(sort: "distance_desc")
    paths = listed_user_paths
    assert_operator paths.index(user_path(@bob)), :<, paths.index(user_path(@carol))
  end

  test "sort by rating keeps unreviewed partners last in both directions" do
    # Bob has a review; Carol has none, so she sorts last whichever way we go.
    get users_path(sort: "rating_desc")
    desc = listed_user_paths
    assert_operator desc.index(user_path(@bob)), :<, desc.index(user_path(@carol))

    get users_path(sort: "rating_asc")
    asc = listed_user_paths
    assert_operator asc.index(user_path(@bob)), :<, asc.index(user_path(@carol))
  end

  test "an unexpected sort value falls back to the default order without error" do
    get users_path(sort: "bogus")
    assert_response :success
    assert_partner_listed @bob
    assert_partner_listed @carol
  end

  test "index shows an empty state when a search matches no partners" do
    # Far-away coords (Montreal): no Boston fixtures fall within range.
    get users_path(query: "Boston, MA", latitude: 45.5308, longitude: -73.6176)
    assert_response :success

    assert_select ".empty-state", 1
    assert_select ".empty-state-title", text: "No partners match your search"
    refute_partner_listed @bob
  end

  test "index renders a labelled sort control" do
    get users_path
    assert_select "label[for=sort]", text: "Sort by"
    # aria-label keeps the control named even where the visible label is hidden.
    assert_select "select[name=sort][aria-label=?]", "Sort by"
  end

  test "the message and add-partner buttons disable on submit" do
    # bob and carol have no partner link or chatroom yet, so bob sees both the
    # Message and Add Partner actions on carol's profile.
    sign_in @bob
    get user_path(@carol)
    assert_response :success

    assert_select "button[data-turbo-submits-with=?]", "Opening…"
    assert_select "button[data-turbo-submits-with=?]", "Sending…"
  end

  test "the partner accept and reject buttons disable on submit" do
    # carol has a pending request to alice, so alice (the requestee) sees both.
    get user_path(@carol)
    assert_response :success

    assert_select "button[data-turbo-submits-with=?]", "Saving…", count: 2
  end
end

ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

# Keep the geocoder completely offline in tests. Both User and Event geocode
# their address after validation, which would otherwise hit Nominatim over the
# network and make the suite slow, flaky and unusable in CI.
Geocoder.configure(lookup: :test, ip_lookup: :test)
Geocoder::Lookup::Test.set_default_stub(
  [ { "coordinates" => [ 42.3601, -71.0589 ], "address" => "Boston, MA, USA" } ]
)

class ActiveSupport::TestCase
  # Run tests in parallel with specified workers
  parallelize(workers: :number_of_processors)

  # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
  fixtures :all

  # A one-to-one chatroom between two users.
  def create_chatroom(user1, user2)
    Chatroom.create!(user_a: user1, user_b: user2)
  end

  # A user whose id contains `user`'s id with a digit after it (7 -> 70).
  # Membership used to be matched with SQL LIKE "%_<id>_%", where "_" is a
  # wildcard, so this user's rooms leaked to `user`.
  def create_lookalike_of(user)
    attributes = users(:carol).attributes.slice(
      "weight", "height", "belt", "years_of_experience", "address",
      "gender", "training_style", "latitude", "longitude"
    )
    User.create!(attributes.merge(
      id: user.id * 10, first_name: "Look", last_name: "Alike",
      email: "lookalike-#{user.id}@example.com", password: "password123"
    ))
  end

  # The SQL statements run inside the block, for asserting on query shape/count.
  def capture_sql(&block)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
    queries
  end
end

class ActionDispatch::IntegrationTest
  # Lets request tests authenticate with `sign_in(user)` without driving the
  # Devise login form (which would render the full asset-pipeline layout).
  include Devise::Test::IntegrationHelpers
end

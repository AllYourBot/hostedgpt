require "test_helper"

class User::ZonedTest < ActiveSupport::TestCase
  test "time_zone is saved in preferences & must be a zone Rails knows" do
    user = users(:keith)
    user.update!(time_zone: "Berlin", dark_mode: "dark")
    assert_equal "Berlin", user.reload.preferences["time_zone"], "The time zone should live in preferences"
    assert_equal "dark", user.dark_mode, "Setting the time zone should keep the other preferences"

    user.time_zone = "Not/AZone"
    refute user.valid?, "An unknown zone should be rejected"
    assert user.errors.added?(:time_zone, :inclusion), "The error should be on time_zone"

    user.time_zone = "America/Adak"
    assert user.valid?, "A US zone the select offers by its IANA name should be accepted"
  end

  test "zone is the user's time zone, or the app's when they HAVE NOT chosen one" do
    assert_equal Time.zone_default, users(:keith).zone, "A user without a zone should get the app's"

    users(:keith).time_zone = "Tokyo"
    assert_equal "Tokyo", users(:keith).zone.name, "A user's chosen zone should be used"
  end

  test "a user WITHOUT preferences keeps them nil when saved" do
    user = User.create!(first_name: "First", last_name: "Last")
    assert_nil user.reload.preferences, "Validating the time zone should not create an empty preferences hash"
  end
end

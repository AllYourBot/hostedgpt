require "test_helper"

class CurrentTest < ActiveSupport::TestCase
  test "setting the user switches to THEIR time zone & clearing it goes back to the app's" do
    users(:keith).update!(time_zone: "Berlin")

    Current.set(user: users(:keith)) do
      assert_equal "Berlin", Time.zone.name, "Acting for a user should use their time zone"
    end
    assert_equal Time.zone_default, Time.zone, "Leaving the user should restore the app's time zone"
  end

  test "a user WITHOUT a time zone uses the app's" do
    Current.set(user: users(:rob)) do
      assert_equal Time.zone_default, Time.zone, "A user who hasn't chosen a zone should get the app's default"
    end
  end

  test "reset goes back to the app's time zone" do
    users(:keith).update!(time_zone: "Berlin")
    Current.user = users(:keith)

    Current.instance.reset
    assert_equal Time.zone_default, Time.zone, "Resetting Current should restore the app's time zone"
  end
end

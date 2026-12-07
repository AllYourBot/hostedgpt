require "application_system_test_case"

class ScheduledPromptsTest < ApplicationSystemTestCase
  setup do
    login_as users(:keith)
  end

  test "a new scheduled prompt starts in the browser's time zone" do
    visit new_scheduled_prompt_path

    browser_zone = page.evaluate_script("Intl.DateTimeFormat().resolvedOptions().timeZone")
    expected = ApplicationController.helpers.time_zone_names_by_iana[browser_zone]
    skip "The test browser's zone #{browser_zone} has no Rails zone to select" unless expected

    assert_equal expected, find("select[name='scheduled_prompt[time_zone]']").value, "The time zone select should start on the browser's zone"
  end
end

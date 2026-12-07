require "test_helper"

class ScheduledPromptsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @scheduled_prompt = scheduled_prompts(:morning_briefing)
    login_as users(:keith)
  end

  test "should get index in the main layout with the assistants sidebar" do
    @scheduled_prompt.update_column(:next_run_at, Time.utc(2026, 11, 24, 14))

    get scheduled_prompts_url
    assert_response :success
    assert_select "turbo-frame#conversation h1", I18n.t("app.scheduled_prompts.index_title"), "The page should render in the conversation frame like the Bookmarks page"
    assert_select "#nav-container [data-role='assistant']", { minimum: 1 }, "The sidebar should list the user's assistants, not the settings menu"
    assert_select "li[data-role='scheduled-prompt']", { count: users(:keith).scheduled_prompts.count }, "Every scheduled prompt should be listed"
    assert_select "##{dom_id(@scheduled_prompt)} a[data-role='scheduled-prompt-link'][data-turbo-frame='_top'][href=?]", edit_scheduled_prompt_path(@scheduled_prompt), { count: 1 }, "Each entry should open its edit page"
    assert_contains_text "##{dom_id(@scheduled_prompt)}", "every weekday at 8am"
    assert_contains_text "##{dom_id(@scheduled_prompt)}", "Samantha"
    assert_contains_text "##{dom_id(@scheduled_prompt)}", "Tue Nov 24, 8:00 AM"
    assert_select "a[data-role='new-scheduled-prompt'][href=?]", new_scheduled_prompt_path, { count: 1 }, "The page should offer Add New"
    assert_select "p#no-scheduled-prompts", false, "The empty-state notice should not show when there are prompts"
  end

  test "should get index IN GERMAN" do
    @scheduled_prompt.update_column(:next_run_at, Time.utc(2026, 11, 24, 14))

    get scheduled_prompts_url(locale: :de)
    assert_response :success
    assert_contains_text "##{dom_id(@scheduled_prompt)}", "24.11.2026, 08:00 Uhr"
  end

  test "should get index showing PAUSED for a disabled prompt" do
    @scheduled_prompt.update!(enabled: false)
    get scheduled_prompts_url
    assert_contains_text "##{dom_id(@scheduled_prompt)}", "Paused"
  end

  test "should get index showing WHY a prompt paused after failures" do
    @scheduled_prompt.update!(enabled: false, consecutive_failures: 3)
    get scheduled_prompts_url
    assert_contains_text "##{dom_id(@scheduled_prompt)}", "Paused after 3 failed runs"
  end

  test "should get index WITHOUT a list when the user HAS NO scheduled prompts" do
    get logout_url
    login_as users(:rob)
    get scheduled_prompts_url
    assert_response :success
    assert_select "ul#scheduled-prompts", { count: 0 }, "There should be no list to render"
    assert_select "p#no-scheduled-prompts", I18n.t("app.scheduled_prompts.none")
  end

  test "should get new in the main layout with the assistants sidebar" do
    get new_scheduled_prompt_url
    assert_response :success
    assert_select "turbo-frame#conversation h1", I18n.t("app.scheduled_prompts.new_title"), "The page should render in the conversation frame like the Bookmarks page"
    assert_select "#nav-container [data-role='assistant']", { minimum: 1 }, "The sidebar should list the user's assistants, not the settings menu"
    assert_select "form[action=?][data-turbo-frame='_top']", scheduled_prompts_path, { count: 1 }, "Saving should navigate the whole page so the flash shows"
    assert_select "textarea[name=?]", "scheduled_prompt[prompt]"
    assert_select "input[name=?]", "scheduled_prompt[schedule]"
    assert_select "select[name=?] option", "scheduled_prompt[assistant_id]", count: users(:keith).assistants.count
    assert_select "select[name=?] option[selected]", "scheduled_prompt[time_zone]", Time.zone.to_s
  end

  test "new should start in the USER'S time zone WITHOUT detecting the browser's" do
    users(:keith).update!(time_zone: "Berlin")

    get new_scheduled_prompt_url
    assert_select "select[name=?] option[selected]", "scheduled_prompt[time_zone]", "(GMT+01:00) Berlin"
    assert_select "select[name=?][data-controller]", "scheduled_prompt[time_zone]", { count: 0 }, "The user's chosen zone should not be replaced by the browser's"
  end

  test "new should preselect the BROWSER'S time zone when the user HAS NOT chosen one" do
    get new_scheduled_prompt_url
    assert_select "select[name=?][data-controller='browser-time-zone']", "scheduled_prompt[time_zone]", { count: 1 }, "A fresh new prompt should start in the browser's zone"
    names = JSON.parse(css_select("select[name='scheduled_prompt[time_zone]']").first["data-browser-time-zone-names-value"])
    assert_equal "Eastern Time (US & Canada)", names["America/New_York"], "The controller should get the IANA-to-option map"
  end

  test "a re-rendered new form should KEEP the submitted time zone instead of the browser's" do
    post scheduled_prompts_url, params: { scheduled_prompt: {
      assistant_id: assistants(:samantha).id, prompt: "Hi", schedule: "sometimes", time_zone: "Berlin"
    } }
    assert_response :unprocessable_content
    assert_select "select[name=?][data-controller]", "scheduled_prompt[time_zone]", { count: 0 }, "The browser's zone should not override the user's pick"
    assert_select "select[name=?] option[selected]", "scheduled_prompt[time_zone]", "(GMT+01:00) Berlin"
  end

  test "edit should KEEP the prompt's time zone instead of the browser's" do
    get edit_scheduled_prompt_url(@scheduled_prompt)
    assert_select "select[name=?][data-controller]", "scheduled_prompt[time_zone]", { count: 0 }, "Editing should not move an existing prompt to the browser's zone"
  end

  test "should create scheduled prompt & name its first run" do
    travel_to Time.utc(2026, 11, 23, 12) do # a Monday
      assert_difference "ScheduledPrompt.count", 1 do
        post scheduled_prompts_url, params: { scheduled_prompt: {
          assistant_id: assistants(:keith_claude35).id, prompt: "Weekly recap", schedule: "every friday at 5pm", time_zone: "Eastern Time (US & Canada)"
        } }
      end
    end

    assert_redirected_to scheduled_prompts_url
    assert_equal "Saved. Next run: Fri Nov 27, 5:00 PM", flash[:notice], "Naming the first run lets the user catch a misread schedule"
    scheduled_prompt = ScheduledPrompt.last
    assert_equal users(:keith), scheduled_prompt.user, "The scheduled prompt should belong to the current user"
    assert_equal assistants(:keith_claude35), scheduled_prompt.assistant
    assert_equal Time.utc(2026, 11, 27, 22), scheduled_prompt.next_run_at, "The first run should be Friday 5pm Eastern"
  end

  test "should not create scheduled prompt with an UNRECOGNIZED schedule" do
    assert_no_difference "ScheduledPrompt.count" do
      post scheduled_prompts_url, params: { scheduled_prompt: {
        assistant_id: assistants(:samantha).id, prompt: "Hi", schedule: "sometimes"
      } }
    end
    assert_response :unprocessable_content
    assert_contains_text "body", "isn't a schedule we recognize"
  end

  test "should not create scheduled prompt for ANOTHER USER'S assistant" do
    assert_no_difference "ScheduledPrompt.count" do
      post scheduled_prompts_url, params: { scheduled_prompt: {
        assistant_id: assistants(:rob_gpt4).id, prompt: "Hi", schedule: "every day at noon"
      } }
    end
    assert_response :unprocessable_content
  end

  test "should edit scheduled prompt in the main layout with the assistants sidebar" do
    get edit_scheduled_prompt_url(@scheduled_prompt)
    assert_response :success
    assert_select "turbo-frame#conversation h1", I18n.t("app.scheduled_prompts.editing_title"), "The page should render in the conversation frame like the Bookmarks page"
    assert_select "#nav-container [data-role='assistant']", { minimum: 1 }, "The sidebar should list the user's assistants, not the settings menu"
    assert_select "form[action=?] button", scheduled_prompt_path(@scheduled_prompt), { text: I18n.t("app.scheduled_prompts.delete") }, "The edit page should offer Delete"
    assert_select "input[name=?][value=?]", "scheduled_prompt[schedule]", "every weekday at 8am"
    assert_select "form[action=?] button#run-now", run_scheduled_prompt_path(@scheduled_prompt)
    assert_select "#paused-for-failures", false, "A healthy prompt should not explain a pause"
  end

  test "should edit a prompt PAUSED AFTER FAILURES with the reason & a link to its latest run" do
    latest = @scheduled_prompt.run!.conversation
    @scheduled_prompt.update!(enabled: false, consecutive_failures: 3)

    get edit_scheduled_prompt_url(@scheduled_prompt)

    assert_response :success
    assert_contains_text "#paused-for-failures", "its last 3 runs failed"
    assert_select "#paused-for-failures a[href=?]", conversation_messages_path(latest), 1, "The notice should link to the latest run"
  end

  test "should update scheduled prompt" do
    patch scheduled_prompt_url(@scheduled_prompt), params: { scheduled_prompt: { schedule: "every day at noon", enabled: "0" } }

    assert_redirected_to scheduled_prompts_url
    assert_equal "Saved", flash[:notice], "A disabled prompt has no next run to name"
    @scheduled_prompt.reload
    assert_equal "every day at noon", @scheduled_prompt.schedule
    refute @scheduled_prompt.enabled?, "The prompt should be disabled"
    assert_nil @scheduled_prompt.next_run_at, "A disabled prompt should have no next run"
  end

  test "should destroy scheduled prompt" do
    assert_difference "ScheduledPrompt.count", -1 do
      delete scheduled_prompt_url(@scheduled_prompt)
    end
    assert_redirected_to scheduled_prompts_url
    assert_equal "Deleted", flash[:notice]
  end

  test "on run should post the prompt now, queue the reply & open the new conversation" do
    assert_difference "Conversation.count", 1 do
      assert_enqueued_with(job: GetNextAIMessageJob) do
        post run_scheduled_prompt_url(@scheduled_prompt)
      end
    end

    message = Message.user.last
    assert_equal @scheduled_prompt.prompt, message.content_text
    assert_redirected_to conversation_messages_url(message.conversation, version: message.version)
  end

  test "should redirect with an alert for ANOTHER USER'S scheduled prompt" do
    get logout_url
    login_as users(:rob)

    get edit_scheduled_prompt_url(@scheduled_prompt)
    assert_redirected_to scheduled_prompts_url
    assert_equal "The scheduled prompt could not be found", flash[:alert]
  end
end

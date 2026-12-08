require "application_system_test_case"

class ConversationMessagesEditTest < ApplicationSystemTestCase
  setup do
    @user = users(:keith)
    login_as @user

    @conversation = conversations(:greeting)
    visit_and_scroll_wait conversation_messages_path(@conversation)
    @message = messages(:alive)
    @msg = last_user_message
    @btn = @msg.find_role("message-edit")
    @msg.hover
  end

  test "there is no edit icon beneath messages with images" do
    visit_and_scroll_wait conversation_messages_path(conversations(:attachment))
    wait_for_images_to_load

    third = find_messages.third
    assert_equal messages(:examine_this).content_text, third.find_role("content-text").text

    third.hover
    assert_no_selector "##{third[:id]} [data-role='message-edit']"

    assert_true "First message has an edit icon" do
      first_message.hover
      page.all("##{first_message[:id]} [data-role='message-edit']").count == 1
    end # Hitting a race condition when we do this one as an assert_selector, not sure why
  end

  test "edit icon shows a tooltip" do
    @btn.hover
    assert_shows_tooltip @btn, "Edit"
  end

  test "clicking edit activates a form with cancel, clicking cancel reverts" do
    @btn.hover
    @btn.click

    assert_text "Cancel"
    @msg.find_role("cancel").click

    assert_no_selector "[data-role='cancel']"
  end

  test "clicking edit, changing text, and pressing CTRL+ENTER saves and submits like the button" do
    @btn.hover
    @btn.click

    fill_in "edit-message-#{@message.id}", with: "Don't think of a pink elephant."
    find_field("edit-message-#{@message.id}").send_keys [:control, :enter]

    assert_current_path conversation_messages_path(@conversation, version: 2)
    assert_text "Don't think of a pink elephant"
  end

  test "clicking edit, changing text, saving updates the message text, previous navigates back" do
    @btn.hover
    @btn.click

    fill_in "edit-message-#{@message.id}", with: "Don't think of a pink elephant."

    assert_current_path conversation_messages_path(@conversation, version: 1)

    @msg.find_role("save").click
    assert_no_selector "[data-role='save']"

    assert_current_path conversation_messages_path(@conversation, version: 2)
    assert_text "Don't think of a pink elephant"

    @msg = last_user_message
    assert_equal "Don't think of a pink elephant.", @msg.find_role("content-text").text

    @msg.hover
    previous = @msg.find_role("previous")
    previous.hover
    previous.click

    assert_current_path conversation_messages_path(@conversation, version: 1)
    assert_text @message.content_text

    @msg = last_user_message
    assert_equal @message.content_text, @msg.find_role("content-text").text
  end

  test "clicking edit, changing text, saving in place updates the message without a new version and keeps the reply" do
    message_count = find_messages.length

    @btn.hover
    @btn.click

    fill_in "edit-message-#{@message.id}", with: "Don't think of a pink elephant."
    @msg.find_role("save-in-place").click
    assert_no_selector "[data-role='save-in-place']"

    assert_current_path conversation_messages_path(@conversation, version: 1)
    assert_text "Don't think of a pink elephant"

    @msg = last_user_message
    assert_equal "Don't think of a pink elephant.", @msg.find_role("content-text").text, "The message should show the edited text"
    assert_includes last_message.find_role("content-text").text, "No, I'm a bot.", "The reply beneath it should be kept"
    assert_equal message_count, find_messages.length, "Saving in place should not add any messages"
    assert_no_selector "[data-role='previous']", visible: :all
  end

  test "clicking edit on an assistant's reply, changing text, saving changes the reply in place without a new version" do
    reply = messages(:im_a_bot)
    message_count = find_messages.length

    last_message.hover
    last_message.find_role("reply-edit").click

    fill_in "edit-message-#{reply.id}", with: "No, I'm a bot."
    assert_no_selector "[data-role='save']"
    last_message.find_role("save-in-place").click
    assert_no_selector "[data-role='save-in-place']"

    assert_current_path conversation_messages_path(@conversation, version: 1)
    assert_no_text "I can also help with writing"
    assert_equal "No, I'm a bot.", last_message.find_role("content-text").text, "The reply should show the edited text"
    assert_equal message_count, find_messages.length, "Saving a reply should not add any messages"
    assert_no_selector "[data-role='previous']", visible: :all
  end

  test "clicking edit on an assistant's reply, changing text, and pressing CTRL+ENTER saves it in place" do
    reply = messages(:im_a_bot)

    last_message.hover
    last_message.find_role("reply-edit").click

    fill_in "edit-message-#{reply.id}", with: "No, I'm a bot."
    find_field("edit-message-#{reply.id}").send_keys [:control, :enter]
    assert_no_selector "[data-role='save-in-place']"

    assert_current_path conversation_messages_path(@conversation, version: 1)
    assert_no_text "I can also help with writing"
    assert_equal "No, I'm a bot.", last_message.find_role("content-text").text, "The reply should show the edited text"
    assert_no_selector "[data-role='previous']", visible: :all
  end
end

require "test_helper"

class ConversationsPublicTest < ActionDispatch::IntegrationTest
  setup do
    @conversation = conversations(:greeting)
    @conversation.ensure_share_token!
  end

  test "public_show displays conversation without authentication" do
    get public_conversation_path(@conversation.share_token)

    assert_response :success
    assert_select "h2", text: @conversation.title
  end

  test "public_show shows messages" do
    get public_conversation_path(@conversation.share_token)

    assert_response :success
    # Check that at least some message content is displayed
    assert_match "Keith Schacht", response.body
    assert_match "Samantha", response.body
  end

  test "public_show LEAVES OUT tool results and the replies that only called a tool, as the conversation page does" do
    conversation = conversations(:weather)
    conversation.ensure_share_token!

    get public_conversation_path(conversation.share_token)

    assert_response :success
    assert_select "[data-role='message']", 2, "Only the user's question and the assistant's answer should be shown"
    assert_select "[data-role='content-text']", { text: messages(:weather_tool_result).content_text, count: 0 }, "The raw tool result should not be published"
    assert_contains_text "[data-role='message']:first-child [data-role='content-text']", messages(:check_weather).content_text
    assert_contains_text "[data-role='message']:last-child [data-role='content-text']", messages(:weather_explained).content_text
  end

  test "public_show KEEPS a tool's note to the user, as the conversation page does" do
    conversation = conversations(:memorize)
    conversation.ensure_share_token!

    get public_conversation_path(conversation.share_token)

    assert_response :success
    assert_select "[data-role='message']", 3, "The question, the tool's note and the answer should be shown"
    assert_select "[data-role='content-text']", { text: "Memory updated", count: 1 }, "The tool's message_to_user should be shown"
  end

  test "public_show renders a reply's markdown and code blocks the way the conversation page does" do
    get public_conversation_path(@conversation.share_token)

    assert_response :success
    assert_select "[data-role='content-text'] pre.language-sql code", { text: "SELECT * FROM users" }, "The code block should be rendered"
    assert_select "[data-role='content-text'] p code", { text: "code" }, "Inline code should be rendered"
    assert_no_match "```", response.body, "No markdown fence should be shown as text"
    assert_select "[data-role='content-text'] b", { count: 0 }, "HTML a user typed should stay escaped"
  end

  test "public_show names each reply after the assistant that WROTE IT, not the conversation's current assistant" do
    messages(:yes_i_do).update_column(:assistant_id, assistants(:keith_claude3).id)

    get public_conversation_path(@conversation.share_token)

    assert_response :success
    assert_select "[data-role='from']", { text: assistants(:keith_claude3).name, count: 1 }, "The regenerated reply should carry its own assistant's name"
    assert_select "[data-role='from']", { text: assistants(:samantha).name }, "The other replies should still be Samantha's"
  end

  test "public_show returns 404 for invalid token" do
    get public_conversation_path("invalid-token")
    assert_response :not_found
  end

  test "public_show does not require authentication" do
    # Ensure we're not logged in
    delete logout_path if defined?(logout_path)

    get public_conversation_path(@conversation.share_token)
    assert_response :success
  end
end
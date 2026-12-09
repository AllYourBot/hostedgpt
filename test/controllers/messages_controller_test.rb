require "test_helper"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  include ActionDispatch::TestProcess::FixtureFile

  setup do
    @message = messages(:hear_me)
    @conversation = @message.conversation
    @user = @conversation.user
    @assistant = @conversation.assistant
    login_as @user
  end

  test "index REDIRECTS if no version is provided" do
    get conversation_messages_url(@conversation)
    assert_redirected_to conversation_messages_url(@conversation, version: 1)
    follow_redirect!
    assert_response :success
  end

  test "index REDIRECTS to the latest version KEEPING the share flag" do
    get conversation_messages_url(@conversation, share: true)
    assert_redirected_to conversation_messages_url(@conversation, version: 1, share: true),
      "The sidebar's Share link should still open the share modal after the version redirect"
  end

  test "index OPENS the share modal when asked to share" do
    get conversation_messages_url(@conversation, version: 1, share: true)

    assert_select "#share-modal[data-modal-open-on-connect-value='true']", { count: 1 },
      "The share modal should open itself when the page loads"
  end

  test "index leaves the share modal CLOSED when not asked to share" do
    get conversation_messages_url(@conversation, version: 1)

    assert_select "#share-modal", { count: 1 }, "The share modal should still be on the page for the header's Share button"
    assert_select "#share-modal[data-modal-open-on-connect-value]", { count: 0 }, "The share modal should not open itself"
  end

  test "index DOES NOT REDIRECT if version is provided" do
    get conversation_messages_url(@conversation, version: 1)
    assert_response :success
  end

  test "index marks an UNREAD conversation read & removes its sidebar dot" do
    @conversation.update_column(:unread, true)

    get conversation_messages_url(@conversation, version: 1)

    assert_response :success
    refute @conversation.reload.unread?, "Opening the conversation should mark it read"
    assert_select "turbo-stream[action=remove][target=?]", "conversation_#{@conversation.id}-unread", 1,
      "A frame-only visit leaves the sidebar alone, so the page should remove the opened conversation's dot itself"
  end

  test "index removes the sidebar dot even when opened through the VERSIONLESS sidebar link" do
    @conversation.update_column(:unread, true)

    get conversation_messages_url(@conversation)
    assert_redirected_to conversation_messages_url(@conversation, version: 1)
    assert @conversation.reload.unread?, "The redirecting request should leave the conversation for the page that renders"

    follow_redirect!
    assert_select "turbo-stream[action=remove][target=?]", "conversation_#{@conversation.id}-unread", 1,
      "The page the sidebar link lands on should remove the dot"
  end

  test "index of an ALREADY READ conversation removes nothing" do
    get conversation_messages_url(@conversation, version: 1)

    assert_response :success
    assert_select "turbo-stream[action=remove]", false, "There is no dot to remove"
  end

  test "should get new" do
    get new_assistant_message_url(@assistant)
    assert_response :success
  end

  test "the new-chat page renders the disabled bookmark control with its unavailable tooltip" do
    get new_assistant_message_url(@assistant)
    assert_response :success
    assert_select "button[disabled][data-tip=?]", I18n.t("app.conversations.ui.bookmark_unavailable"), count: 2 # both header variants render the disabled branch
  end

  test "bookmark toggle answers a turbo-stream update of the message's bookmark span" do
    post bookmark_message_url(@message), as: :turbo_stream

    assert_response :success
    assert_includes response.body, %(turbo-stream action="update" target="message_#{@message.id}-bookmark")
    assert_includes response.body, %(data-role="unbookmark-message")
    assert @message.bookmarked?(@user)
  end

  test "bookmarked and unbookmarked messages render their icon states through the preloaded fast path" do
    messages(:yes_i_do).bookmark!(@user)

    get conversation_messages_url(@conversation, version: 1)

    assert_response :success
    assert_select "#message_#{messages(:yes_i_do).id}-bookmark [data-role='unbookmark-message']"
    assert_select "#message_#{messages(:hear_me).id}-bookmark [data-role='bookmark-message']"
  end

  test "unbookmarking from the page removes the entry and refreshes the nav frame" do
    @message.bookmark!(@user)
    bookmark = @message.user.bookmarks.find_by(bookmarkable: @message)

    post unbookmark_message_url(@message), params: {from_bookmarks: true}, as: :turbo_stream

    assert_response :success
    assert_includes response.body, %(turbo-stream action="remove" target="#{dom_id(bookmark)}")
    assert_includes response.body, %(turbo-stream action="update" target="nav-conversations")
    assert_not_includes response.body, "data-conversation-bookmark-toggle" # a message toggle never touches the chat header's conversation control
    assert_not @message.bookmarked?(@user)
  end

  test "unbookmark toggle re-renders the outline state and removes the bookmark" do
    @message.bookmark!(@user)

    post unbookmark_message_url(@message), as: :turbo_stream

    assert_response :success
    assert_includes response.body, %(data-role="bookmark-message")
    assert_not @message.bookmarked?(@user)
  end

  test "non-JS bookmark post answers 204 no content" do
    post bookmark_message_url(@message)

    assert_response :no_content
    assert @message.bookmarked?(@user)
  end

  test "rapid double-post stays idempotent" do
    post bookmark_message_url(@message)
    post bookmark_message_url(@message)

    assert_response :no_content
    assert_equal 1, @message.bookmarks.count
  end

  test "foreign message id follows set_message's redirect behavior" do
    foreign = messages(:filter_map)

    assert_no_difference "Bookmark.count" do
      post bookmark_message_url(foreign)
    end

    assert_response :unauthorized
  end

  test "user and assistant messages render the bookmark toggle; tool messages do not" do
    tool_message = messages(:weather_tool_result)

    get conversation_messages_url(@conversation, version: 1)
    assert_response :success
    assert_select "#message_#{messages(:hear_me).id}-bookmark"
    assert_select "#message_#{messages(:yes_i_do).id}-bookmark"

    get conversation_messages_url(tool_message.conversation, version: 1)
    assert_response :success
    assert_select "#message_#{tool_message.id}-bookmark", count: 0
  end

  test "a streamed partial re-render of a bookmarked message still shows the solid icon" do
    Current.user = nil # the streaming job renders broadcasts without a signed-in user
    message = messages(:yes_i_do)
    message.bookmark!(message.user)

    html = ApplicationController.render(
      partial: "messages/message",
      locals: {message:, streamed: true, only_scroll_down_if_was_bottom: true, message_counter: message.index}
    )

    assert_includes html, %(data-role="unbookmark-message")
  ensure
    Current.user = nil
  end

  test "new should mark the assistants that HAVE context files in the nav column" do
    get new_assistant_message_url(@assistant)
    assert_response :success

    assert_select "#assistant_#{assistants(:samantha).id} [data-role='context-files'][title=?]", I18n.t("app.assistants.ui.context_files"), { count: 1 },
      "The assistant with an uploaded context file should show the context files icon"
    assert_select "#assistants [data-role='context-files']", { count: 1 }, "Assistants without context files should not show the icon"
  end

  test "new should NOT mark an assistant whose only documents are the images it generated" do
    documents(:background).destroy!
    GeneratedImage.new(Base64.strict_encode64(file_fixture("cat.png").binread)).attach_to!(messages(:image_generation_explained))
    assert_equal assistants(:samantha), messages(:image_generation_explained).documents.last.assistant, "The generated image should record the assistant that made it"

    get new_assistant_message_url(@assistant)
    assert_response :success

    assert_select "#assistants [data-role='context-files']", { count: 0 }, "A generated image is not a context file, so no assistant should show the icon"
  end

  test "should show message" do
    get message_url(@message)
    assert_response :success
  end

  test "index and show point the edit link at the version being viewed" do
    message = messages(:message0_v1)
    edit_path = edit_assistant_message_path(message.assistant, message, version: 2)

    get conversation_messages_url(message.conversation, version: 2)
    assert_select "#message_#{message.id} a[data-role='message-edit'][href=?]", edit_path, { count: 1 },
      "Editing from the conversation should come back to the viewed version"

    get message_url(message, version: 2)
    assert_select "#message_#{message.id} a[data-role='message-edit'][href=?]", edit_path, { count: 1 },
      "Editing again after Cancel should still come back to the viewed version"
  end

  test "index offers to reset the conversation's share link in the share modal" do
    get conversation_messages_url(@conversation, version: 1)

    assert_response :success
    assert_select "#share-modal form[action=?][data-turbo-frame='_top'][data-action='turbo:submit-start->modal#close']",
      conversation_share_link_path(@conversation), { count: 1 },
      "The share modal should have a form that resets the link, closing the modal before the whole page morphs"
    assert_select "#share-modal form[action=?] input[name='_method'][value='delete']", conversation_share_link_path(@conversation), { count: 1 },
      "The reset form should delete the current share link"
    assert_select "#share-modal button[data-role='reset-share-link'][data-turbo-confirm=?]", I18n.t("app.share.confirm_reset"), { count: 1 },
      "Resetting should ask for confirmation first"
  end

  test "should get new WITH one image starter among the conversation starters" do
    get new_assistant_message_url(@assistant)
    assert_response :success

    image_starter_titles = I18n.t("app.conversations.image_starters").map { it[:title] }
    starter_titles = assigns(:conversation_starters).map(&:first)

    assert_equal 4, starter_titles.size
    assert_equal 1, (starter_titles & image_starter_titles).size
  end

  test "should get new WITH the assistant's own conversation starters in place of the default ones" do
    questions = ["What should I cook tonight?", "Plan my week"]
    @assistant.update!(conversation_starters: questions)

    get new_assistant_message_url(@assistant)
    assert_response :success

    assert_equal questions, assigns(:conversation_starters).map(&:first), "The assistant's starters should be shown in the order they were saved"
    questions.each do |question|
      assert_select "form[action=?] input[name=?][value=?]", assistant_messages_path(@assistant), "message[content_text]", question,
        { count: 1 }, "Clicking a starter should send its question as written"
    end
  end

  test "should NOT show message when not owned by the logged in user" do
    message_not_owned_by_user = messages(:filter_map)
    assert_not_equal @user, message_not_owned_by_user.conversation.user

    get message_url(message_not_owned_by_user)
    assert_response :unauthorized
  end

  test "should get edit" do
    get edit_assistant_message_url(@assistant, @message)
    assert_response :success
  end

  test "edit offers Save & Submit to branch AND Save to change the message in place, both keeping the viewed version" do
    message = messages(:message0_v1)

    get edit_assistant_message_url(message.assistant, message, version: 2)
    assert_response :success

    assert_select "form[action=?] input[name=?][value=?]", assistant_messages_path(message.assistant), "message[branched]", "true", { count: 1 },
      "Save & Submit should still post a new branched version"
    assert_select "button[data-role='save-in-place'][formaction=?][formmethod='post'][name='_method'][value='patch']",
      message_path(message, version: 2), { count: 1 }, "Save should send the text to update and come back to the viewed version"
    assert_select "a[data-role='cancel'][href=?]", message_path(message, version: 2), { count: 1 },
      "Cancel should come back to the viewed version"
  end

  test "edit of an ASSISTANT's reply offers only Save, which changes the reply in place and keeps the viewed version" do
    reply = messages(:yes_i_do)

    get edit_assistant_message_url(reply.assistant, reply, version: 1)
    assert_response :success

    assert_select "form[action=?] input[name='_method'][value='patch']", message_path(reply, version: 1), { count: 1 },
      "The form itself should patch the reply, so the keyboard shortcut saves it too"
    assert_select "textarea#edit-message-#{reply.id}", { text: reply.content_text, count: 1 }, "The reply's text should be in the edit box"
    assert_select "[data-role='save-in-place']", { count: 1 }, "Save should be offered"
    assert_select "[data-role='save']", { count: 0 }, "A reply should not offer Save & Submit"
    assert_select "input[name='message[branched]']", { count: 0 }, "A reply's form should not carry the branching fields"
    assert_select "a[data-role='cancel'][href=?]", message_path(reply, version: 1), { count: 1 },
      "Cancel should come back to the viewed version"
  end

  test "should create message when conversation_id is provided" do
    assert_difference "Message.count", 2 do
      post assistant_messages_url(@assistant), params: { message: { conversation_id: @message.conversation_id, content_text: @message.content_text } }
    end

    assert_redirected_to conversation_messages_url(@conversation, version: 1)
    assert_equal @conversation.id, Message.last.conversation_id
  end

  test "should create message marked as spoken when it came from voice" do
    post assistant_messages_url(@assistant), params: { message: { conversation_id: @message.conversation_id, content_text: "Hello", spoken: true } }

    assert @conversation.messages.user.order(:created_at).last.spoken?
  end

  test "should create message AND create conversation when conversation_id is nil" do
    assert_difference "Message.count", 2 do
      assert_difference "Conversation.count", 1 do
        post assistant_messages_url(@assistant), params: { message: { content_text: @message.content_text } }
      end
    end

    conversation = Message.last.conversation
    assert_instance_of Conversation, conversation
    assert_redirected_to conversation_messages_url(conversation, version: 1)
    assert_equal @assistant, conversation.assistant
    assert_equal @user, conversation.user
  end

  test "after creating message with index and version it saves those details and redirects to the version of the message" do
    assert_difference "Message.count", 2 do
      post assistant_messages_url(@assistant), params: { message: {
        conversation_id: @message.conversation_id,
        content_text: @message.content_text,
        index: 1,
        version: 2,
        branched: true,
        branched_from_version: 1,
      }}
    end

    message1, message2 = Message.last(2)
    assert_equal 1, message1.index
    assert_equal 2, message1.version
    assert_equal 2, message2.index
    assert_equal 2, message2.version
    assert_redirected_to conversation_messages_url(@conversation, version: 2)
  end

  test "should create message with image attachment" do
    test_file = fixture_file_upload("cat.png", "image/png")
    assert_difference "Conversation.count", 1 do
      assert_difference "Document.count", 1 do
        assert_difference "Message.count", 2 do
          post assistant_messages_url(@assistant), params: { message: { documents_attributes: {"0": {file: test_file}}, content_text: @message.content_text } }
        end
      end
    end

    (user_msg, _asst_msg) = Message.last(2)
    assert_equal Document.last, user_msg.documents.first
  end

  test "should create message with multiple image attachments" do
    cat_file = fixture_file_upload("cat.png", "image/png")
    dog_file = fixture_file_upload("cat.png", "image/png")

    assert_difference "Conversation.count", 1 do
      assert_difference "Document.count", 2 do
        assert_difference "Message.count", 2 do
          post assistant_messages_url(@assistant), params: { message: {
            documents_attributes: { "0": { file: cat_file }, "1": { file: dog_file } },
            content_text: @message.content_text
          } }
        end
      end
    end

    (user_msg, _asst_msg) = Message.last(2)
    assert_equal 2, user_msg.documents.count
    assert_equal Document.last(2).to_set, user_msg.documents.to_set
  end

  test "should create message with PDF attachment" do
    # Create a simple PDF file for testing
    pdf_content = "%PDF-1.4\n1 0 obj\n<<\n/Type /Catalog\n/Pages 2 0 R\n>>\nendobj\n2 0 obj\n<<\n/Type /Pages\n/Kids [3 0 R]\n/Count 1\n>>\nendobj\n3 0 obj\n<<\n/Type /Page\n/Parent 2 0 R\n/MediaBox [0 0 612 792]\n>>\nendobj\nxref\n0 4\n0000000000 65535 f \n0000000009 00000 n \n0000000058 00000 n \n0000000115 00000 n \ntrailer\n<<\n/Size 4\n/Root 1 0 R\n>>\nstartxref\n174\n%%EOF"

    # Create a temporary PDF file
    test_file = Tempfile.new(["test", ".pdf"])
    test_file.write(pdf_content)
    test_file.rewind

    # Create a proper test file using the same pattern as the image test
    pdf_file = fixture_file_upload(test_file.path, "application/pdf")

    assert_difference "Conversation.count", 1 do
      assert_difference "Document.count", 1 do
        assert_difference "Message.count", 2 do
          post assistant_messages_url(@assistant), params: { message: { documents_attributes: {"0": {file: pdf_file}}, content_text: @message.content_text } }
        end
      end
    end

    (user_msg, _asst_msg) = Message.last(2)
    assert_equal Document.last, user_msg.documents.first
    assert_equal "application/pdf", user_msg.documents.first.file.content_type
    assert user_msg.has_document_pdf?

    test_file.close
    test_file.unlink
  end

  test "should fail to create message when there is no content_text" do
    post assistant_messages_url(@assistant), params: { message: { content_text: nil } }
    assert_response :unprocessable_content
  end

  test "should fail to create message when there are no params" do
    post assistant_messages_url(@assistant)
    assert_response :bad_request
  end

  test "should fail to create a message when index and version are an invalid combination" do
    post assistant_messages_url(@assistant), params: { message: {
      conversation_id: @message.conversation_id,
      content_text: @message.content_text,
      index: 1,
      version: 10,
    }}
    assert_response :unprocessable_content
  end

  test "update succeeds and redirect to message's EXISTING VERSION" do
    message = messages(:message2_v1)

    patch message_url(message), params: { message: { id: message.id, content_text: "new message" } }
    assert_redirected_to conversation_messages_url(message.conversation, version: 1)
  end

  test "update succeeds and redirect to DIFFERENT VERSION when update has a new version in the URL" do
    message = messages(:message2_v1)

    patch message_url(message, version: 2), params: { message: { id: message.id } }
    assert_redirected_to conversation_messages_url(message.conversation, version: 2)
  end

  test "update saves an edit IN PLACE, ignoring the branching fields the edit form carries for Save & Submit" do
    message = messages(:message0_v1)

    assert_no_difference "Message.count", "Saving in place should not add a new version" do
      assert_no_enqueued_jobs only: GetNextAIMessageJob do
        patch message_url(message, version: 2), params: { message: {
          conversation_id: message.conversation_id,
          index: message.index,
          branched: true,
          branched_from_version: message.version,
          content_text: "What's your favorite food?",
        } }
      end
    end
    assert_redirected_to conversation_messages_url(message.conversation, version: 2)

    message.reload
    assert_equal "What's your favorite food?", message.content_text, "The edited text should be saved"
    assert_equal [0, 1], [message.index, message.version], "The message should stay where it was in the conversation"
    assert_not message.branched?, "The message should not be marked as branched"
    assert_nil message.branched_from_version, "The message should not have branched from anything"
    assert_includes message.conversation.messages.for_conversation_version(2).to_a, message,
      "Every version sharing the message should show the edited text"
  end

  test "update with BLANK text saves nothing and shows the edit form again" do
    message = messages(:message0_v1)

    patch message_url(message, version: 2), params: { message: { content_text: "" } }
    assert_response :unprocessable_content

    assert_equal "What's your favorite color?", message.reload.content_text, "A blank edit should not be saved"
    assert_select "textarea#edit-message-#{message.id}", { count: 1 }, "The edit form should be shown again"
  end

  test "update saves an edit to an ASSISTANT's reply in place, keeping the rest of the conversation" do
    reply = messages(:yes_i_do)

    assert_no_difference "Message.count", "Saving a reply should not add a new version" do
      assert_no_enqueued_jobs only: GetNextAIMessageJob do
        patch message_url(reply, version: 1), params: { message: { content_text: "Yes, I can hear you." } }
      end
    end
    assert_redirected_to conversation_messages_url(reply.conversation, version: 1), "Saving should come back to the viewed version"

    reply.reload
    assert_equal "Yes, I can hear you.", reply.content_text, "The edited reply should be saved"
    assert_equal [1, 1], [reply.index, reply.version], "The reply should stay where it was in the conversation"
  end

  test "update with BLANK text for an ASSISTANT's reply saves nothing and shows the edit form again" do
    reply = messages(:yes_i_do)
    original_text = reply.content_text

    patch message_url(reply, version: 1), params: { message: { content_text: "" } }
    assert_response :unprocessable_content

    assert_equal original_text, reply.reload.content_text, "A blank edit should not empty the reply"
    assert_select "textarea#edit-message-#{reply.id}", { count: 1 }, "The edit form should be shown again"
  end

  test "update STOPS a reply by saving its cancelled_at" do
    message = messages(:im_a_bot)

    patch message_url(message), params: { message: { cancelled_at: Time.current } }
    assert_redirected_to conversation_messages_url(message.conversation, version: 1)

    assert_not_nil message.reload.cancelled_at, "The reply should be marked as stopped"
    assert_equal message, @user.reload.last_cancelled_message, "The user should be recorded as stopping this reply"
  end

  test "index shows an edit link on an assistant's FINISHED reply that keeps the viewed version" do
    reply = messages(:yes_i_do)

    get conversation_messages_url(@conversation, version: 1)

    assert_select "#message_#{reply.id} a[data-role='reply-edit'][href=?]", edit_assistant_message_path(reply.assistant, reply, version: 1),
      { count: 1 }, "A finished reply should have an edit link"
    assert_select "#message_#{reply.id} [data-role='message-edit']", { count: 0 },
      "The reply's link must not be a message-edit link, which ↑ in the composer opens for the user's last message"
  end

  test "index shows NO edit link on a reply STILL being written" do
    @conversation.messages.create! role: :user, content_text: "You there?", assistant: @assistant
    reply = @conversation.latest_message_for_version(:latest)
    assert reply.assistant? && reply.content_text.nil?, "The latest message should be the reply waiting to be written"

    get conversation_messages_url(@conversation, version: 1)

    assert_select "#message_#{reply.id}", { count: 1 }, "The reply being written should be on the page"
    assert_select "#message_#{reply.id} [data-role='reply-edit']", { count: 0 }, "A reply still being written should not be editable"
  end

  test "index shows a retry button for a message which failed to generate" do
    latest_message = @conversation.latest_message_for_version(:latest)
    latest_message.update! content_text: "(I received a blank response.)", failed_at: Time.current

    get conversation_messages_url(@conversation, version: latest_message.version)
    assert_select '[data-role="retry"]:not(.hidden)'
    assert_select '[data-role="retry-button"]'
  end

  test "index shows the sources an assistant reply CITED" do
    latest_message = @conversation.latest_message_for_version(:latest)
    latest_message.update! content_citations: [{ "url" => "https://rubyonrails.org/", "title" => "Ruby on Rails" }]

    get conversation_messages_url(@conversation, version: latest_message.version)
    assert_select '[data-role="sources"] a[href="https://rubyonrails.org/"]', { text: "Ruby on Rails" }, "The cited source should be listed under the reply"
  end

  test "index shows NO sources list for a reply WITHOUT citations" do
    get conversation_messages_url(@conversation, version: 1)
    assert_select '[data-role="sources"]', { count: 0 }, "There should be no sources list without citations"
  end

  test "index hides the retry button behind the watchdog while a message is still generating" do
    @conversation.messages.create! role: :user, content_text: "You there?", assistant: @assistant

    get conversation_messages_url(@conversation, version: 1)
    assert_select '[data-role="retry"].hidden'
    assert_select '[data-controller~="stream-watchdog"]'
  end

  test "index shows an assistant's thinking collapsed once the reply is done" do
    latest_message = @conversation.latest_message_for_version(:latest)
    latest_message.update! thinking_text: "Let me work through this...", thinking_signature: "sig-abc"

    get conversation_messages_url(@conversation, version: latest_message.version)
    assert_select "details[data-role='thinking-text']:not([open])", text: /Let me work through this\.\.\./
  end

  test "index hides an assistant's thinking when the user turned it off" do
    latest_message = @conversation.latest_message_for_version(:latest)
    latest_message.update! thinking_text: "Let me work through this...", thinking_signature: "sig-abc"
    @conversation.user.update!(show_thinking: false)

    get conversation_messages_url(@conversation, version: latest_message.version)
    assert_select "details[data-role='thinking-text']", false
  end

  test "index shows no thinking block for a message without thinking" do
    get conversation_messages_url(@conversation, version: 1)
    assert_select "details[data-role='thinking-text']", false
  end

  test "index shows no retry button for a message which generated successfully" do
    get conversation_messages_url(@conversation, version: 1)
    assert_select '[data-role="retry"]', false
  end

  test "index shows a button for each AskUser choice under the LATEST question" do
    question = ask_user_question(choices: ["Free", "Pro"])

    get conversation_messages_url(@conversation, version: question.version)
    assert_select '[data-role="ask-user"]', 1, "The latest question should offer its choices"
    assert_select '[data-role="ask-user-choice"]', 2, "There should be one button per choice"
    assert_select "[data-role='ask-user'] input[name='message[content_text]'][value='Pro']", 1, "Picking Pro should send Pro as the user's message"
    assert_select "[data-role='ask-user'] input[name='message[index]'][value='#{question.index + 1}']", 2, "The answer should go right after the question"
  end

  test "index shows NO stop button while an AskUser question waits for an answer" do
    question = ask_user_question(choices: ["Free", "Pro"])

    get conversation_messages_url(@conversation, version: question.version)
    assert_select "#cancel", false, "A paused reply is not still generating, so there is nothing to stop"
  end

  test "index shows NO choice buttons once the question is no longer the latest message" do
    question = ask_user_question(choices: ["Free", "Pro"])
    @conversation.messages.create! role: :user, content_text: "Pro", assistant: @assistant

    get conversation_messages_url(@conversation, version: question.version)
    assert_select '[data-role="ask-user"]', false, "An answered question should not offer its choices again"
  end

  test "index shows NO choice buttons for an AskUser question WITHOUT choices" do
    question = ask_user_question(choices: [])

    get conversation_messages_url(@conversation, version: question.version)
    assert_select '[data-role="ask-user"]', false, "With no choices the user just types their answer"
  end

  test "index ESCAPES html in an AskUser choice" do
    question = ask_user_question(choices: ["<b>bold</b>"])

    get conversation_messages_url(@conversation, version: question.version)
    assert_select '[data-role="ask-user-choice"] b', false, "A choice's markup should not render"
    assert_select '[data-role="ask-user-choice"]', { text: "<b>bold</b>" }, "A choice should be shown as plain text"
  end

  test "create RECORDS the user's IP address when they use their IP location" do
    @user.update!(use_ip_location: true)

    post assistant_messages_url(@assistant), params: { message: { conversation_id: @conversation.id, content_text: "Hi" } },
      env: { "REMOTE_ADDR" => "1.2.3.4" }
    assert_equal "1.2.3.4", @user.reload.ip_location["ip"], "The request's IP address should be stored"
  end

  test "create DOES NOT RECORD the user's IP address when they don't use their IP location" do
    post assistant_messages_url(@assistant), params: { message: { conversation_id: @conversation.id, content_text: "Hi" } },
      env: { "REMOTE_ADDR" => "1.2.3.4" }
    assert_nil @user.reload.ip_location, "No IP address should be stored"
  end

  test "create with a picked choice saves it as the user's message and queues the reply" do
    question = ask_user_question(choices: ["Free", "Pro"])

    assert_enqueued_with(job: GetNextAIMessageJob) do
      post assistant_messages_url(@assistant), params: { message: {
        conversation_id: @conversation.id, assistant_id: @assistant.id, content_text: "Pro", index: question.index + 1, version: question.version,
      } }
    end

    answer = @conversation.messages.user.order(:created_at).last
    assert_equal "Pro", answer.content_text, "The picked choice should be the user's message"
    assert_equal question.index + 1, answer.index, "The answer should follow the question"
  end

  test "index shows a continue button for the latest reply when it WAS CUT OFF at the token limit" do
    latest_message = @conversation.latest_message_for_version(:latest)
    latest_message.update! truncated_at: Time.current

    get conversation_messages_url(@conversation, version: latest_message.version)
    assert_select '[data-role="continue"]', 1, "The cut-off reply should offer Continue"
    assert_select '[data-role="continue-button"]', 1, "The Continue button should be rendered"
    assert_select '[data-role="retry"]', false, "A cut-off reply did not fail, so it should not offer Retry"
  end

  test "index shows no continue button for a cut-off reply which IS NO LONGER the latest message" do
    latest_message = @conversation.latest_message_for_version(:latest)
    latest_message.update! truncated_at: Time.current
    @conversation.messages.create! role: :user, content_text: "Never mind", assistant: @assistant

    get conversation_messages_url(@conversation, version: latest_message.version)
    assert_select '[data-role="continue"]', false, "Continue only makes sense on the conversation's latest reply"
  end

  test "index shows no continue button for a reply which finished on its own" do
    get conversation_messages_url(@conversation, version: 1)
    assert_select '[data-role="continue"]', false, "A complete reply should not offer Continue"
  end

  test "without an app_url, index embeds only the thumbnails and leaves each modal image to load when opened" do
    conversation = conversations(:attachments)
    images = conversation.messages.flat_map(&:documents).select(&:has_image?)
    images.each { it.send(:wait_for_file_variant_to_process!, :small) }

    downloads = 0
    counter = ActiveSupport::Notifications.subscribe("service_download.active_storage") { downloads += 1 }

    stub_custom_config_value(:app_url, nil) do
      get conversation_messages_url(conversation, version: 1)
    end

    assert_response :success
    assert_equal images.size, downloads, "Only each image's thumbnail should be downloaded"
    assert_select "[data-image-modal][data-image-loader-lazy-value='true']", { count: images.size }, "Every modal image should wait to be opened"
    assert_select "[data-image-modal][data-image-loader-url-value^='/rails/active_storage/representations/redirect/']", { count: images.size }, "Every modal image should be a link, not a data URL"
    assert_select "[data-image-modal] img[src='']", { count: images.size }, "No modal image should start loading on render"
  ensure
    ActiveSupport::Notifications.unsubscribe(counter)
  end

  test "messages can still be viewed when attached to a soft-deleted assistant" do
    @assistant.deleted!
    get conversation_messages_url(@conversation, version: 1)
    assert @conversation.messages.count > 0
    assert_select 'div[data-role="message"]', count: @conversation.messages.count
  end

  test "when assistant is not deleted the deleted-blurb is hidden but the composer is visible" do
    get conversation_messages_url(@conversation, version: 1)
    assert_response :success
    assert_contains_text "main footer", "Samantha has been deleted and cannot assist any longer."
    assert_select "div#composer"
    assert_select "div#composer.hidden", false
  end

  test "when assistant supports images the attachment picker offers images and PDFs" do
    get conversation_messages_url(@conversation, version: 1)
    assert_select "#attach-button"
    assert_select "input#attachment_picker[accept=?]", "image/*,.pdf"
  end

  test "when assistant doesn't support images the attachment picker still offers PDFs" do
    get conversation_messages_url(conversations(:trees), version: 1)
    assert_select "#attach-button"
    assert_select "input#attachment_picker[accept=?]", ".pdf"
  end

  test "the composer is hidden when viewing a list of messages attached to an assistant that has been soft-deleted" do
    @assistant.deleted!
    get conversation_messages_url(@conversation, version: 1)
    assert_response :success
    assert_contains_text "main footer", "Samantha has been deleted and cannot assist any longer."
    assert_select "footer div.hidden p.text-center", false
    assert_select "div#composer.hidden"
  end

  test "viewing messages in a conversation which has history but the assistant has been soft deleted, the conversation history can still be viewed" do
    @assistant.deleted!
    message = messages(:message2_v1)

    patch message_url(message, version: 2), params: { message: { id: message.id } }
    assert_redirected_to conversation_messages_url(message.conversation, version: 2)

    get conversation_messages_url(message.conversation, version: 2)
    assert_response :success
    assert_contains_text "main", "Where were you born"
  end

  test "when there are many assistants only a few are shown in the nav bar" do
    5.times do |x|
      @user.assistants.create! name: "New assistant #{x+1}", language_model: LanguageModel.find_by(api_name: "gpt-3.5-turbo")
    end
    get conversation_messages_url(@conversation, version: 1)
    @user.assistants.ordered.each do |assistant|
      assert_select %{div[data-radio-behavior-id-param="#{assistant.id}"] a[data-role="name"]}
    end
    @user.assistants.ordered.each_with_index do |assistant, index|
      # The selected assistant is always shown, regardless of its position in the list
      if index < Assistant::MAX_LIST_DISPLAY || assistant == @assistant
        assert_select %{div[data-role="assistant"][data-radio-behavior-id-param="#{assistant.id}"] a[data-role="name"]}
        assert_select %{div.hiden[data-role="assistant"][data-radio-behavior-id-param="#{assistant.id}"] a[data-role="name"]}, false
      else
        assert_select %{div.hidden[data-role="assistant"][data-radio-behavior-id-param="#{assistant.id}"] a[data-role="name"]}
      end
    end
  end

  private

  def ask_user_question(choices:)
    call = { type: "function", id: "call_ask", function: { name: "askuser_ask_user", arguments: { question: "Which plan?", choices: } } }
    @conversation.messages.create!(role: :assistant, content_text: "", assistant: @assistant, content_tool_calls: [call], processed_at: Time.current, version: :latest)
    @conversation.messages.create!(role: :tool, assistant: @assistant, tool_call_id: "call_ask", content_tool_calls: call,
      content_text: { message_to_user: "Which plan?", choices: }.to_json, processed_at: Time.current, version: :latest)
  end
end

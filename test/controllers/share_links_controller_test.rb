require "test_helper"

class ShareLinksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @conversation = conversations(:greeting)
    @old_token = @conversation.ensure_share_token!
    login_as @conversation.user
  end

  test "destroy RESETS the share link so the old one stops working & goes back to the conversation with a notice" do
    delete conversation_share_link_url(@conversation), headers: { "Referer" => conversation_messages_url(@conversation, version: 1) }

    assert_redirected_to conversation_messages_url(@conversation, version: 1), "Should go back to the conversation version the user was viewing"
    assert_equal I18n.t("app.flashes.share_links.reset"), flash[:notice], "The user should be told the old link no longer works"

    new_token = @conversation.reload.share_token
    assert new_token.present?, "The conversation should get a new share token"
    assert_not_equal @old_token, new_token, "The share token should have changed"

    get public_conversation_url(@old_token)
    assert_response :not_found, "The old link should no longer show the conversation"

    get public_conversation_url(new_token)
    assert_response :success, "The new link should show the conversation"
  end

  test "destroy goes to the conversation when there is NO page to go back to" do
    delete conversation_share_link_url(@conversation)

    assert_redirected_to conversation_messages_url(@conversation), "Should fall back to the conversation"
  end

  test "destroy leaves ANOTHER USER's conversation alone" do
    rob_conversation = conversations(:debugging)
    rob_token = rob_conversation.ensure_share_token!

    delete conversation_share_link_url(rob_conversation)

    assert_response :not_found, "Someone else's conversation should be a 404"
    assert_equal rob_token, rob_conversation.reload.share_token, "Someone else's share link should not change"
  end

  test "destroy requires a login" do
    get logout_path

    delete conversation_share_link_url(@conversation)

    assert_redirected_to login_url, "A logged out request should be sent to log in"
    assert_equal @old_token, @conversation.reload.share_token, "The share link should not change without a login"
  end
end

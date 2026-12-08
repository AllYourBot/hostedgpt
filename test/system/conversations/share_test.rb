require "application_system_test_case"

class ConversationsShareTest < ApplicationSystemTestCase
  setup do
    @conversation = conversations(:greeting)
    login_as users(:keith)
    visit conversation_messages_path(@conversation, version: 1)
  end

  test "resetting the share link closes the modal with a notice and the modal then offers a new, working link" do
    old_url = open_share_modal_and_read_url

    accept_confirm(I18n.t("app.share.confirm_reset")) do
      click_element "#share-modal [data-role='reset-share-link']"
    end

    assert_text I18n.t("app.flashes.share_links.reset")
    assert_no_selector "#share-modal[open]"

    new_url = open_share_modal_and_read_url
    assert_not_equal old_url, new_url, "The share modal should offer a new link"

    visit new_url
    assert_text messages(:yes_i_do).content_text
  end

  private

  def open_share_modal_and_read_url
    click_element "#wide-header button[data-tip='#{I18n.t("app.conversations.ui.share")}']"
    assert_selector "#share-modal[open]"
    find("#share-modal [data-share-target='urlInput']").value
  end
end

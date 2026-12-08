class ShareLinksController < ApplicationController
  before_action :set_conversation

  # Every conversation has a share link, so deleting one gives the conversation a new link the owner hasn't shared yet.
  def destroy
    @conversation.reset_share_token!
    redirect_back fallback_location: conversation_messages_path(@conversation), notice: I18n.t("app.flashes.share_links.reset"), status: :see_other
  end

  private

  # find (not find_by) so that someone else's conversation, or one that does not exist, is a 404.
  def set_conversation
    @conversation = Current.user.conversations.find(params[:conversation_id])
  end
end

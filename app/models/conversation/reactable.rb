module Conversation::Reactable
  extend ActiveSupport::Concern

  included do
    has_many :reactions, dependent: :destroy
  end

  def user_emojis(reacting_user = user)
    if reactions.loaded?
      reactions.select { it.user_id == reacting_user&.id }.map(&:emoji)
    else
      reactions.where(user: reacting_user).pluck(:emoji)
    end
  end

  # insert_all, not create: the unique index absorbs a concurrent duplicate instead of raising.
  def react!(reacting_user, emoji)
    now = Time.current
    reactions.insert_all(
      [{ user_id: reacting_user.id, conversation_id: id, emoji: emoji, created_at: now, updated_at: now }],
      unique_by: :index_reactions_on_user_conversation_and_emoji
    )
  end

  def unreact!(reacting_user, emoji)
    reactions.where(user: reacting_user, emoji: emoji).destroy_all
  end
end

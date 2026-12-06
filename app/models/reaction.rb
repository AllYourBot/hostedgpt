class Reaction < ApplicationRecord
  EMOJIS = %w[👍 ❤️ 🎉 😄 🤔 👎].freeze

  belongs_to :user
  belongs_to :conversation

  scope :reacted_for, ->(user) { where(user: user) }

  validates :emoji, presence: true, inclusion: { in: EMOJIS }
  validates :user_id, uniqueness: { scope: %i[conversation_id emoji] }
end

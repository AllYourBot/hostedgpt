class Reaction < ApplicationRecord
  EMOJIS = %w[👍 ❤️ 🎉 😄 🤔 👎].freeze

  belongs_to :user
  belongs_to :conversation

  validates :emoji, presence: true, inclusion: { in: EMOJIS }
  validates :user_id, uniqueness: { scope: %i[conversation_id emoji] }
end

class Reaction < ApplicationRecord
  # The one place the fixed emoji set is declared: the picker and the server-side inclusion
  # validation both read it, so the UI cannot drift from what the model accepts.
  EMOJIS = %w[👍 ❤️ 🎉 😄 🤔 👎].freeze

  belongs_to :user
  belongs_to :conversation

  scope :reacted_for, ->(user) { where(user: user) }

  validates :emoji, presence: true, inclusion: { in: EMOJIS }
  validates :user_id, uniqueness: { scope: %i[conversation_id emoji] }
end

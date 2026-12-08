class Message < ApplicationRecord
  include DocumentImage, Version, Cancellable, Toolable, Bookmarkable

  belongs_to :assistant
  belongs_to :conversation, inverse_of: :messages
  belongs_to :content_document, class_name: "Document", inverse_of: :message, optional: true
  belongs_to :run, optional: true
  has_one :latest_assistant_message_for, class_name: "Conversation", inverse_of: :last_assistant_message, dependent: :nullify

  include Billable

  enum :role, %w[user assistant tool].index_by(&:to_sym)

  delegate :user, to: :conversation

  attribute :role, default: :user

  before_validation :create_conversation, on: :create, if: -> { conversation.blank? }, prepend: true

  validates :role, presence: true
  validates :content_text, presence: true, unless: :assistant?
  # A reply's text starts out blank while it is being written, but once saved it can only be edited, not emptied.
  validates :content_text, presence: true, on: :update, if: -> { assistant? && content_text_in_database.present? }
  validate  :validate_conversation,  if: -> { conversation.present? && Current.user }
  validate  :validate_assistant,     if: -> { assistant.present? && Current.user }

  after_create :start_assistant_reply, if: :user?
  after_create :set_last_assistant_message, if: :assistant?
  after_save :update_assistant_on_conversation, if: -> { saved_change_to_assistant_id? && assistant.present? && conversation.present? }

  scope :ordered, -> { latest_version_for_conversation }

  def name_for_api
    # TODO: We should sanitize name within the database since we don't need to support crazy characters
    case role
    when "user" then user.first_name[/\A[a-zA-Z0-9_-]+/]
    when "assistant" then assistant.name[/\A[a-zA-Z0-9_-]+/]
    end
  end

  def finished?
    processed? &&
      (content_text.present? || content_tool_calls.present?)
  end

  def not_finished? = !finished?

  def request_reply
    reply = conversation.latest_message_for_version(version)
    GetNextAIMessageJob.perform_later(user.id, reply.id, assistant.id)
  end

  # Tool calls can sit between the user's words and this reply, so walk back to the user message that started it.
  def replying_to_speech?
    conversation.messages.for_conversation_version(version).where("messages.index < ?", index).select(&:user?).last&.spoken? || false
  end

  private

  def create_conversation
    self.conversation = Conversation.create!(user: Current.user, assistant:)
  end

  def validate_conversation
    errors.add(:conversation, "is invalid") unless conversation.user == Current.user
  end

  def validate_assistant
    errors.add(:assistant, "is invalid") unless assistant.user == Current.user
  end

  def start_assistant_reply
    conversation.messages.create!(
      assistant:,
      role: :assistant,
      content_text: nil,
      version:,
      index: index + 1
    )
  end

  def set_last_assistant_message = conversation.update!(last_assistant_message: self)

  def update_assistant_on_conversation
    return if conversation.assistant == assistant
    conversation.update!(assistant:)
  end


end

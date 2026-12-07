class User < ApplicationRecord
  include Personable, Registerable, Locatable

  # The interface size, as a percent of the default size.
  UI_SCALE_RANGE = 70..170

  has_secure_password validations: false
  has_person_name

  # Profile picture attachment
  has_one_attached :profile_picture do |attachable|
    attachable.variant :thumbnail, resize_to_limit: [50, 50], preprocessed: true
    attachable.variant :small, resize_to_limit: [100, 100], preprocessed: true
    attachable.variant :medium, resize_to_limit: [200, 200], preprocessed: true
  end

  has_many :assistants, -> { not_deleted }
  has_many :assistants_including_deleted, class_name: "Assistant", inverse_of: :user, dependent: :destroy
  has_many :language_models, -> { not_deleted }
  has_many :language_models_including_deleted, class_name: "LanguageModel", dependent: :destroy
  has_many :api_services, -> { not_deleted }
  has_many :api_services_including_deleted, class_name: "APIService", dependent: :destroy
  has_many :bookmarks, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many :credentials, dependent: :destroy
  has_many :memories, dependent: :destroy
  has_many :connectors, dependent: :destroy
  has_many :scheduled_prompts, dependent: :destroy

  has_one :password_credential, -> { type_is("PasswordCredential") }, class_name: "Credential", inverse_of: :user
  has_one :google_credential, -> { type_is("GoogleCredential") }, class_name: "Credential", inverse_of: :user
  has_one :gmail_credential, -> { type_is("GmailCredential") }, class_name: "Credential", inverse_of: :user
  has_one :google_tasks_credential, -> { type_is("GoogleTasksCredential") }, class_name: "Credential", inverse_of: :user
  has_one :google_calendar_credential, -> { type_is("GoogleCalendarCredential") }, class_name: "Credential", inverse_of: :user
  has_one :microsoft_graph_credential, -> { type_is("MicrosoftGraphCredential") }, class_name: "Credential", inverse_of: :user
  has_one :http_header_credential, -> { type_is("HttpHeaderCredential") }, class_name: "Credential", inverse_of: :user

  belongs_to :last_cancelled_message, class_name: "Message", optional: true

  scope :ordered, -> { order(:registered_at) }

  validates :first_name, presence: true
  validates :last_name, presence: true, on: :create, unless: :creating_google_credential?

  # Profile picture validations
  validate :profile_picture_validation
  # Only when preferences change: reading time_zone turns nil preferences into {}.
  validate :time_zone_is_known, if: :will_save_change_to_preferences?

  accepts_nested_attributes_for :credentials
  store_accessor :preferences, :dark_mode, :nav_closed, :show_thinking, :ask_follow_ups, :provider_web_search, :ui_scale, :time_zone, :feature

  def dark_mode = super.presence || "system"

  def nav_closed=(value)
    super(value.nil? ? nil : value.to_b)
  end

  def show_thinking? = show_thinking.nil? || show_thinking.to_b

  def show_thinking=(value)
    super(value.nil? ? nil : value.to_b)
  end

  def ask_follow_ups? = ask_follow_ups.nil? || ask_follow_ups.to_b

  def ask_follow_ups=(value)
    super(value.nil? ? nil : value.to_b)
  end

  # Off by default: Anthropic bills each web search.
  def provider_web_search? = provider_web_search.to_b

  def provider_web_search=(value)
    super(value.nil? ? nil : value.to_b)
  end

  def ui_scale = super || 100

  def zone = Time.find_zone(time_zone) || Time.zone_default

  # Kept inside the slider's range, and anything that isn't a whole number goes back to the default.
  def ui_scale=(value)
    super(Integer(value.to_s, 10, exception: false)&.clamp(UI_SCALE_RANGE))
  end

  # Not via password_credential: that has_one doesn't autosave a changed existing record.
  def new_password=(password)
    return if password.blank?

    credential = credentials.find { it.is_a?(PasswordCredential) } || credentials.build(type: "PasswordCredential")
    credential.password = password
  end

  # Profile picture helper methods
  def has_profile_picture? = profile_picture.attached?

  def profile_picture_url(variant = :small)
    return nil unless has_profile_picture?
    return nil unless profile_picture.variable? # e.g. a rejected non-image upload still attached in memory

    # Always route through rails_blob_url rather than calling profile_picture.variant(variant).url directly:
    # the latter needs the variant to already be processed (a VariantRecord to exist), which only happens once
    # the async preprocessing job runs, so it returns nil for a freshly-uploaded picture. rails_blob_url resolves
    # to the representation redirect route, which transforms on demand and works immediately either way.
    Rails.application.routes.url_helpers.rails_blob_url(profile_picture.variant(variant), **AppURL.options)
  end

  # Virtual attribute for removing profile picture
  def remove_profile_picture=(value)
    if value.to_s == "1" && profile_picture.attached?
      profile_picture.purge
    end
  end

  private

  # Any zone Rails knows, as the select offers some US zones by their IANA name ("America/Adak").
  def time_zone_is_known
    errors.add(:time_zone, :inclusion) if time_zone.present? && Time.find_zone(time_zone).nil?
  end

  def profile_picture_validation
    return unless profile_picture.attached?

    # Validate content type
    unless profile_picture.content_type.in?(%w[image/jpeg image/jpg image/png image/gif image/webp])
      errors.add(:profile_picture, "must be a valid image format (JPEG, PNG, GIF, or WebP)")
    end

    # Validate file size
    if profile_picture.byte_size > 5.megabytes
      errors.add(:profile_picture, "must be less than 5MB")
    end
  end

  def creating_google_credential?
    return false unless credential = credentials.first

    !credential.persisted? && credential.type == "GoogleCredential"
  end
end

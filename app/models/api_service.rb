class APIService < ApplicationRecord
  URL_OPEN_AI = "https://api.openai.com/v1/"
  URL_ANTHROPIC = "https://api.anthropic.com/"
  URL_GROQ = "https://api.groq.com/openai/v1/"
  URL_OPENROUTER = "https://openrouter.ai/api/v1/"
  URL_AIMLAPI = "https://api.aimlapi.com/v1/"
  URL_TRUSTEDROUTER = "https://api.trustedrouter.com/v1/"
  URL_GEMINI = "https://generativelanguage.googleapis.com/v1beta/"
  URL_BRAVE = "https://api.search.brave.com/res/v1/"
  URL_OLLAMA = "http://localhost:11434/v1/"
  TOKEN_REQUIRED_URLS = [URL_OPEN_AI, URL_ANTHROPIC, URL_GEMINI, URL_BRAVE, URL_GROQ, URL_OPENROUTER, URL_AIMLAPI, URL_TRUSTEDROUTER].freeze
  SERVICE_TYPES = %w[AI Search Other].freeze

  belongs_to :user

  has_many :language_models, -> { not_deleted }

  enum :driver, %w[openai anthropic gemini brave].index_by(&:to_sym)

  validates :url, format: URI::DEFAULT_PARSER.make_regexp(%w[http https]), if: -> { url.present? }
  validates :name, :url, presence: true
  validates :service_type, inclusion: { in: SERVICE_TYPES }

  before_validation :set_type

  normalizes :url, with: -> url { url.strip }
  encrypts :token

  normalizes :token, with: -> token { token.strip }

  before_save :soft_delete_language_models, if: -> { deleted_at && deleted_at_changed? && deleted_at_was.nil? }

  scope :ordered, -> { order(:name) }

  def self.chat_provider_identities = AIBackend::Policy.chat_provider_identities

  DIRECT_DRIVERS = %w[openai anthropic gemini].freeze

  def provider_identity
    return :groq if driver == "openai" && url == URL_GROQ
    return :openrouter if driver == "openai" && url == URL_OPENROUTER
    return :aimlapi if driver == "openai" && url == URL_AIMLAPI
    return :trustedrouter if driver == "openai" && url == URL_TRUSTEDROUTER
    return driver.to_sym if DIRECT_DRIVERS.include?(driver)
  end

  # RubyLLM is the transport for every chat provider identity. An identity
  # it can't serve (brave, or a nil driver) yields nil, silently.
  def ai_backend = AIBackend::RubyLLM.supports_identity?(provider_identity) ? AIBackend::RubyLLM : nil

  # Error facts resolve through the identity's policy class, so a Groq
  # or OpenRouter conversation still speaks Groq's or
  # OpenRouter's copy and billing URL, never the generic ones.
  def key_error_message = AIBackend::Policy.key_error_message_for(provider_identity)

  def billing_url = AIBackend::Policy.billing_url_for(provider_identity)

  def provider_name = AIBackend::Policy.for_identity(provider_identity)&.display_name || "AI"

  def requires_token?
    TOKEN_REQUIRED_URLS.include?(url) # other services may require it but we don't always know
  end

  def logo_filename
    case url
    when URL_OPEN_AI then "openai_logo.svg"
    when URL_ANTHROPIC then "claude_logo.svg"
    when URL_GROQ then "groq_logo.svg"
    when URL_OPENROUTER then "openrouter_logo.png"
    when URL_AIMLAPI then "aimlapi_logo.png"
    when URL_TRUSTEDROUTER then "trustedrouter_logo.png"
    when URL_GEMINI then "google_gemini_logo.svg"
    when URL_OLLAMA then "ollama_logo.png"
    end
  end

  def effective_token = token.presence || default_token

  def test_api_service(url = nil, token = nil)
    backend = ai_backend
    return "Error: Testing is not supported for this API service." if backend.nil?
    backend.test_api_service(self, url, token)
  end

  private

  def set_type
    return if service_type.present?

    self.service_type = url == URL_BRAVE ? "Search" : "AI"
  end

  def default_token
    return Setting.default_brave_key if url == URL_BRAVE
    default_llm_key
  end

  def default_llm_key
    return nil unless Feature.default_llm_keys?
    return Setting.default_openai_key if url == URL_OPEN_AI
    return Setting.default_anthropic_key if url == URL_ANTHROPIC
    return Setting.default_groq_key if url == URL_GROQ
    return Setting.default_openrouter_key if url == URL_OPENROUTER
    return Setting.default_aimlapi_key if url == URL_AIMLAPI
    return Setting.default_trustedrouter_key if url == URL_TRUSTEDROUTER
    return Setting.default_gemini_key if url == URL_GEMINI
  end

  def soft_delete_language_models = language_models.each { it.deleted! }
end

module User::Registerable
  extend ActiveSupport::Concern

  included do
    before_create :make_admin_if_first_user
    after_create :create_initial_assistants_etc
  end

  private

  def make_admin_if_first_user
    self.admin = true unless User.exists?
  end

  INITIAL_API_SERVICES = [
    [APIService::URL_OPEN_AI, :openai, "OpenAI"],
    [APIService::URL_ANTHROPIC, :anthropic, "Anthropic"],
    [APIService::URL_GROQ, :openai, "Groq"],
    [APIService::URL_OPENROUTER, :openai, "OpenRouter"],
    [APIService::URL_AIMLAPI, :openai, "AI/ML API"],
    [APIService::URL_TRUSTEDROUTER, :openai, "TrustedRouter"],
    [APIService::URL_GEMINI, :gemini, "Google Gemini"],
    [APIService::URL_BRAVE, :brave, "Brave"],
    [APIService::URL_OLLAMA, :openai, "Ollama"],
  ].freeze

  def create_initial_assistants_etc
    INITIAL_API_SERVICES.each { |url, driver, name| api_services.create!(url:, driver:, name:) }

    LanguageModel.import_from_file(users: [self])
    Assistant.import_from_file(users: [self])
  end
end

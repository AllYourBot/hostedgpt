class AIBackend::Policy::Aimlapi < AIBackend::Policy::Base
  def self.display_name = "AI/ML API"

  def self.key_error_message
    "(You need to enter a valid API key for AI/ML API to use its models. Click your Profile in the bottom " +
      "left and then Settings and then **API Services**. You will find AI/ML API Key instructions.)"
  end

  def self.billing_url = "https://aimlapi.com/app/billing"
end

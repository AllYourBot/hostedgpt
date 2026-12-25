class AIBackend::Policy::Trustedrouter < AIBackend::Policy::Base
  def self.display_name = "TrustedRouter"

  def self.key_error_message
    "(You need to enter a valid API key for TrustedRouter to use its models. Click your Profile in the bottom " +
      "left and then Settings and then **API Services**. You will find TrustedRouter API Key instructions.)"
  end

  def self.billing_url = "https://trustedrouter.com/console/credits"
end

class AIBackend::Policy::Trustedrouter < AIBackend::Policy::Base
  # Names this app to TrustedRouter; the same for every installation.
  def self.attribution_headers = { "X-Title" => "HostedGPT" }

  def self.display_name = "TrustedRouter"

  def self.key_error_message
    "(You need to enter a valid API key for TrustedRouter to use its models. Click your Profile in the bottom " +
      "left and then Settings and then **API Services**. You will find TrustedRouter API Key instructions.)"
  end

  def self.billing_url = "https://trustedrouter.com/console/credits?utm_source=hostedgpt"
end

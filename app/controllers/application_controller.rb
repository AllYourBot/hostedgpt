class ApplicationController < ActionController::Base
  include Authenticate

  helper_method :mobile_device?

  skip_before_action :verify_authenticity_token, if: :api_request?
  before_action :set_locale
  before_action :set_system_ivars

  def default_render(*args)
    if api_request?
      json_payload = user_defined_ivars.map { [ it.to_s[1..], instance_variable_get(it) ] }.to_h
      render json: json_payload, status: :ok
    else
      super(*args)
    end
  end

  def redirect_to(*args)
    if api_request?
      options = args.extract_options!
      status = options[:status]

      if status == :see_other
        render json: options.merge(redirect_to: args.first), status: :ok
        return
      end
    else
      super(*args)
    end
  end

  private

  def set_locale
    I18n.locale = extract_locale_param || I18n.default_locale
  end

  def extract_locale_param
    l = params[:locale]&.to_sym
    return l if l && I18n.available_locales.include?(l)
    nil
  end

  def default_url_options = { locale: (I18n.locale unless I18n.locale == I18n.default_locale) }.compact

  def set_nav_conversations
    @nav_conversations = Conversation.grouped_by_increasing_time_interval_for_user(Current.user)
  end

  def set_nav_assistants
    @nav_assistants = Current.user.assistants.ordered
  end

  # Both reaction endpoints answer identically: 204 on success, 422 on a blank or non-set emoji.
  # One helper so react and unreact cannot drift apart.
  def answer_react
    return head :unprocessable_content unless Reaction::EMOJIS.include?(params[:emoji])

    yield
    head :no_content
  rescue ActiveRecord::RecordInvalid
    head :unprocessable_content
  end

  def set_system_ivars
    @system_ivars = public_ivars
  end

  def public_ivars = instance_variables.select { !it.to_s.starts_with?("@_") }

  def api_request? = request.format.json?

  def mobile_device?
    request.user_agent.to_s.match?(/iPhone|iPod|Android.*Mobile|Windows Phone|BlackBerry|Opera Mini|IEMobile/i)
  end

  def user_defined_ivars = public_ivars - @system_ivars - ["system_ivar"]

  def ensure_manual_login_allowed
    return if manual_login_allowed?
    head :not_found
  end

  def format_and_strip_all_but_first_valid_credential(h)
    # RAILSFIX: Rails form helpers handle the has_many of credentials by using a hash with the id of the hash being the object id
    # This should be fine except the rails update code with a deep has_many expects an array of hashes with an id key-value pair
    # This method does the conversion. I should patch rails to fix the bug because currently it creates instead of updating.

    first_cred = h.dig("personable_attributes", "credentials_attributes").to_a.first
    if first_cred && first_cred[1]["type"] == "PasswordCredential"
      h["personable_attributes"]["credentials_attributes"] = [ has_many_nested_param_to_hash(first_cred) ]
    else
      h["personable_attributes"]["credentials_attributes"] = []
    end
    # This gnarly logic formats the ultimate hash like this:
    # CREATE w/ PASSWORD:
    #   {"email"=>"keith@hostedgpt.com", "personable_type"=>"User", "personable_attributes"=>{"name"=>"John Doe", "credentials_attributes"=>[{"type"=>"PasswordCredential", "password"=>"secret"}]}}
    # CREATE but FORGOT PASSWORD:
    #   {"email"=>"keith@hostedgpt.com", "personable_type"=>"User", "personable_attributes"=>{"name"=>"John Doe", "credentials_attributes"=>[{"type"=>"PasswordCredential", "password"=>""}]}}
    # UPDATE w/ PASSWORD CHANGE:
    #   {"email"=>"keith@hostedgpt.com-2", "personable_attributes"=>{"first_name"=>"Keith-2", "last_name"=>"Schacht-2", "openai_key"=>"abc123-2", "credentials_attributes"=>[{"id"=>"96043068", "type"=>"PasswordCredential", "password"=>"secret2"}]}}
    # UPDATE w/ PASSWORD UN-CHANGED:
    #   {"email"=>"keith@hostedgpt.com-2", "personable_attributes"=>{"first_name"=>"Keith-2", "last_name"=>"Schacht-2", "openai_key"=>"abc123-2", "credentials_attributes"=>[{"id"=>"96043068", "type"=>"PasswordCredential", "password"=>""}]}}
    # UPDATE w/ NO PASSWORD:
    #   {"email"=>"keith@hostedgpt.com-2", "personable_attributes"=>{"id"=>"721687368", "first_name"=>"Keith-2", "last_name"=>"Schacht-2", "openai_key"=>"abc123-2", "credentials_attributes"=>[]}}
    h
  end

  def has_many_nested_param_to_hash(arr)
    id = arr.first.to_i
    hash = arr.second
    id == 0 ? hash : hash.merge("id" => id.to_s)
  end
end

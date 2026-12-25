require "test_helper"

class AIBackend::RubyLLMTest < ActiveSupport::TestCase
  include ActionDispatch::TestProcess::FixtureFile

  setup do
    @conversation = conversations(:attachments)
    @assistant = assistants(:keith_gpt4)
    @user = @conversation.user
  end

  # Provider identity support

  test "supports_identity? covers every chat provider identity and nothing else" do
    assert AIBackend::RubyLLM.supports_identity?(:openai)
    assert AIBackend::RubyLLM.supports_identity?(:anthropic)
    assert AIBackend::RubyLLM.supports_identity?(:gemini)
    assert AIBackend::RubyLLM.supports_identity?(:groq)      # openai-compatible path
    assert AIBackend::RubyLLM.supports_identity?(:openrouter) # native provider
    refute AIBackend::RubyLLM.supports_identity?(:brave)
    refute AIBackend::RubyLLM.supports_identity?(nil)
  end

  test "client returns TestClient::RubyLLM in test environment" do
    assert_equal TestClient::RubyLLM, AIBackend::RubyLLM.client
  end

  test "the OpenAI protocol pin keeps traffic on Chat Completions" do
    # Pins config/initializers/ruby_llm.rb's openai_protocol = :chat_completions.
    assert_equal :chat_completions, RubyLLM.config.openai_protocol
  end

  # Phase 2 — plain text chat, OpenAI only

  test "get_oneoff_message returns text content" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    TestClient::RubyLLM::Chat.stub :text, "Hello, world!" do
      assert_equal "Hello, world!", backend.get_oneoff_message("You are helpful", ["Hi"])
    end
  end

  test "get_oneoff_message passes instructions to chat" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    TestClient::RubyLLM::Chat.stub :text, "Test" do
      backend.get_oneoff_message("Be a poet", ["Hello"])
    end
    assert_equal "Be a poet", TestClient::RubyLLM::Chat.instructions
  end

  test "get_oneoff_message passes params to chat" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    TestClient::RubyLLM::Chat.stub :text, "Test" do
      backend.get_oneoff_message("You are helpful", ["Hi"], { temperature: 0.5 })
    end
    assert_equal({ temperature: 0.5 }, TestClient::RubyLLM::Chat.provider_options)
  end

  test "get_oneoff_message adds preceding messages" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    chat = TestClient::RubyLLM::Chat.new(model: "gpt-4o", provider: :openai, assume_model_exists: true)
    TestClient::RubyLLM::Chat.stub :new, chat do
      TestClient::RubyLLM::Chat.stub :text, "Test" do
        backend.get_oneoff_message("You are helpful", ["First", "Second"])
      end
    end
    assert_equal 2, chat.messages.length
    assert_equal "user", chat.messages.first[:role]
    assert_equal "First", chat.messages.first[:content]
    assert_equal "assistant", chat.messages.last[:role]
    assert_equal "Second", chat.messages.last[:content]
  end

  test "stream_next_conversation_message yields chunk content" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "Streaming response" do
      chunks = []
      result = backend.stream_next_conversation_message { chunks << it }
      assert_equal ["Streaming response"], chunks
      assert_nil result
    end
  end

  test "stream_next_conversation_message marks the message truncated when the reply stops at the output token limit" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "A long answer that stops" do
      TestClient::RubyLLM::Chat.stub :finish_reason, :max_tokens do
        backend.stream_next_conversation_message { |c| }
      end
    end

    assert message.truncated?, "A reply stopped by the token limit should be marked truncated"
  end

  test "stream_next_conversation_message leaves a reply which stopped on its own untruncated" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "A complete answer" do
      backend.stream_next_conversation_message { |c| }
    end

    assert message.not_truncated?, "A reply which ended normally should not be marked truncated"
  end

  test "stream_handler accumulates multiple chunks and captures tokens" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    backend.instance_variable_set(:@stream_response_text, "")
    handler = backend.send(:stream_handler)

    chunk1 = OpenStruct.new(content: "Hello ", tokens: nil)
    chunk2 = OpenStruct.new(content: "world!", tokens: OpenStruct.new(input: 10, output: 3))

    chunks = []
    handler.call(chunk1, ->(c) { chunks << c })
    handler.call(chunk2, ->(c) { chunks << c })

    assert_equal ["Hello ", "world!"], chunks
    assert_equal 10, message.input_token_count
    assert_equal 3, message.output_token_count
  end

  test "stream_handler keeps whitespace-only deltas" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    backend.instance_variable_set(:@stream_response_text, "")
    handler = backend.send(:stream_handler)

    chunks = []
    handler.call(OpenStruct.new(content: "puts", tokens: nil), ->(c) { chunks << c })
    handler.call(OpenStruct.new(content: "\n", tokens: nil), ->(c) { chunks << c })
    handler.call(OpenStruct.new(content: "puts 2", tokens: nil), ->(c) { chunks << c })

    assert_equal ["puts", "\n", "puts 2"], chunks,
      "the transport must forward whitespace-only deltas to the broadcast"
    assert_equal "puts\nputs 2", backend.instance_variable_get(:@stream_response_text),
      "the accumulator must keep whitespace-only deltas or fences glue onto their first line"
  end

  test "stream_handler keeps whitespace-only thinking deltas" do
    message = thinking_message

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    backend.instance_variable_set(:@stream_response_text, "")
    handler = backend.send(:stream_handler)

    chunks = []
    handler.call(OpenStruct.new(content: nil, thinking: OpenStruct.new(text: "derive", tokens: nil), tokens: nil), ->(c) { chunks << c })
    handler.call(OpenStruct.new(content: nil, thinking: OpenStruct.new(text: "\n", tokens: nil), tokens: nil), ->(c) { chunks << c })
    handler.call(OpenStruct.new(content: nil, thinking: OpenStruct.new(text: "derive 2", tokens: nil), tokens: nil), ->(c) { chunks << c })

    assert_equal ["", "", ""], chunks,
      "each thinking chunk broadcasts an empty string while its text accumulates"
    assert_equal "derive\nderive 2", message.thinking_text,
      "whitespace-only thinking deltas must accumulate or thinking paragraphs run together"
  end

  test "stream_handler captures token counts on first occurrence" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    backend.instance_variable_set(:@stream_response_text, "")
    handler = backend.send(:stream_handler)

    token_chunk = OpenStruct.new(content: "Hi", tokens: OpenStruct.new(input: 100, output: 50))
    handler.call(token_chunk, ->(c) { })

    assert_equal 100, message.input_token_count
    assert_equal 50, message.output_token_count
  end

  test "stream_next_conversation_message raises Faraday::ParsingError on blank response" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "" do
      assert_raises(Faraday::ParsingError) do
        backend.stream_next_conversation_message { |c| }
      end
    end
  end

  test "stream_handler raises ConfigurationError on unauthorized" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    handler = backend.send(:stream_handler)

    error_chunk = OpenStruct.new
    error_chunk.define_singleton_method(:content) { raise ::RubyLLM::UnauthorizedError, "Unauthorized" }
    error_chunk.define_singleton_method(:tokens) { nil }

    assert_raises(AIBackend::RubyLLM::ConfigurationError) do
      handler.call(error_chunk, ->(c) { })
    end
  end

  test "stream_handler raises Faraday::TooManyRequestsError on rate limit" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    handler = backend.send(:stream_handler)

    error_chunk = OpenStruct.new
    error_chunk.define_singleton_method(:content) { raise ::RubyLLM::RateLimitError, "Rate limited" }
    error_chunk.define_singleton_method(:tokens) { nil }

    assert_raises(Faraday::TooManyRequestsError) do
      handler.call(error_chunk, ->(c) { })
    end
  end

  test "stream_handler re-raises ResponseCancelled" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    handler = backend.send(:stream_handler)

    error_chunk = OpenStruct.new
    error_chunk.define_singleton_method(:content) { raise GetNextAIMessageJob::ResponseCancelled }
    error_chunk.define_singleton_method(:tokens) { nil }

    assert_raises(GetNextAIMessageJob::ResponseCancelled) do
      handler.call(error_chunk, ->(c) { })
    end
  end

  test "preceding_conversation_messages returns messages with role and content" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    msgs = backend.send(:preceding_conversation_messages)

    assert msgs.present?
    msgs.each do |msg|
      assert_includes msg, :role
      assert_includes msg, :content
      refute_equal "tool", msg[:role].to_s
    end
  end

  test "test_execute returns content for valid model" do
    TestClient::RubyLLM::Chat.stub :text, "Hi there!" do
      result = AIBackend::RubyLLM.test_execute("https://api.openai.com/v1/", "abc", "gpt-4o")
      assert_equal "Hi there!", result
    end
  end

  test "initialize raises ConfigurationError when token is blank" do
    stub_features(default_llm_keys: false) do
      service = @assistant.language_model.api_service
      service.update!(token: "")

      assert_raises(AIBackend::RubyLLM::ConfigurationError) do
        AIBackend::RubyLLM.new(@user, @assistant)
      end
    end
  end

  test "initialize does not raise when token is present" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    assert_instance_of AIBackend::RubyLLM, backend
  end

  test "ruby_llm_context sets openai_api_base and the system role for Groq" do
    @assistant.language_model.api_service.update!(url: APIService::URL_GROQ, driver: "openai")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal APIService::URL_GROQ, context.openai_api_base
    assert_equal true, context.openai_use_system_role # compat vendors expect system, not OpenAI's developer role
  end

  test "ruby_llm_context sets openai_api_base and the system role for OpenRouter" do
    @assistant.language_model.api_service.update!(url: APIService::URL_OPENROUTER, driver: "openai")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal APIService::URL_OPENROUTER, context.openai_api_base
    assert_equal true, context.openai_use_system_role
  end

  test "ruby_llm_context sets openai_api_base and the system role for AI/ML API" do
    @assistant.language_model.api_service.update!(url: APIService::URL_AIMLAPI, driver: "openai")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal APIService::URL_AIMLAPI, context.openai_api_base
    assert_equal true, context.openai_use_system_role
    assert_empty backend.send(:build_chat).headers
  end

  test "ruby_llm_context sets openai_api_base and the system role for TrustedRouter" do
    @assistant.language_model.api_service.update!(url: APIService::URL_TRUSTEDROUTER, driver: "openai")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal APIService::URL_TRUSTEDROUTER, context.openai_api_base
    assert_equal true, context.openai_use_system_role
    assert_equal({ "X-Title" => "HostedGPT" }, backend.send(:build_chat).headers)
  end

  test "AI/ML API key goes only to api.aimlapi.com and is not replayed on a redirect" do
    stub_request(:post, "https://api.aimlapi.com/v1/chat/completions")
      .to_return(status: 307, headers: { "Location" => "https://evil.example/v1/chat/completions" })
    stub_request(:any, /evil\.example/)

    context = ::RubyLLM.context { AIBackend::RubyLLM.configure_context(it, provider: :openai, url: APIService::URL_AIMLAPI, token: "aiml-test-key") }
    chat = ::RubyLLM::Chat.new(model: "openai/gpt-5.4-mini", provider: :openai, assume_model_exists: true, context: context)
    begin
      chat.ask("Hello!")
    rescue StandardError
      nil # a 307 is not a chat reply; only where the key went matters here
    end

    assert_requested :post, "https://api.aimlapi.com/v1/chat/completions",
      headers: { "Authorization" => "Bearer aiml-test-key" }, times: 1
    assert_not_requested :any, /evil\.example/
    assert_not_requested :any, "https://api.openai.com/v1/chat/completions"
  end

  test "TrustedRouter key goes only to api.trustedrouter.com and is not replayed on a redirect" do
    stub_request(:post, "https://api.trustedrouter.com/v1/chat/completions")
      .to_return(status: 307, headers: { "Location" => "https://evil.example/v1/chat/completions" })
    stub_request(:any, /evil\.example/)

    context = ::RubyLLM.context { AIBackend::RubyLLM.configure_context(it, provider: :openai, url: APIService::URL_TRUSTEDROUTER, token: "trustedrouter-test-key") }
    chat = ::RubyLLM::Chat.new(model: "openai/gpt-6-luna", provider: :openai, assume_model_exists: true, context: context)
    begin
      chat.ask("Hello!")
    rescue StandardError
      nil # a 307 is not a chat reply; only where the key went matters here
    end

    assert_requested :post, "https://api.trustedrouter.com/v1/chat/completions",
      headers: { "Authorization" => "Bearer trustedrouter-test-key" }, times: 1
    assert_not_requested :any, /evil\.example/
    assert_not_requested :any, "https://api.openai.com/v1/chat/completions"
  end

  test "ruby_llm_context uses a placeholder key for a keyless openai-compatible server" do
    @assistant.language_model.api_service.update!(url: APIService::URL_OLLAMA, driver: "openai", token: "")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal APIService::URL_OLLAMA, context.openai_api_base
    assert_equal AIBackend::RubyLLM::KEYLESS_OPENAI_KEY, context.openai_api_key
  end

  test "ruby_llm_context keeps the user's key for an openai-compatible server" do
    @assistant.language_model.api_service.update!(url: APIService::URL_OLLAMA, driver: "openai", token: "local-key")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    assert_equal "local-key", backend.send(:ruby_llm_context).openai_api_key
  end

  test "configure_context does not invent a key for a provider that requires one" do
    context = TestClient::RubyLLM::ContextDouble.new
    AIBackend::RubyLLM.configure_context(context, provider: :openai, url: APIService::URL_GROQ, token: nil)
    assert_nil context.openai_api_key
  end

  test "ruby_llm_context does not set openai_api_base for canonical OpenAI URL" do
    @assistant.language_model.api_service.update!(url: APIService::URL_OPEN_AI, driver: "openai")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_nil context.openai_api_base
    assert_nil context.openai_use_system_role
  end

  test "ruby_llm_context sets the service URL as anthropic_api_base for a proxy" do
    @assistant.language_model.api_service.update!(url: "https://anthropic-gateway.example.com/", driver: "anthropic")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal "https://anthropic-gateway.example.com/", context.anthropic_api_base
  end

  test "ruby_llm_context sets the service URL as gemini_api_base for a proxy" do
    @assistant.language_model.api_service.update!(url: "https://gemini-gateway.example.com/", driver: "gemini")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal "https://gemini-gateway.example.com/", context.gemini_api_base
  end

  test "ruby_llm_context leaves the base URLs unset for canonical URLs" do
    @assistant.language_model.api_service.update!(url: APIService::URL_ANTHROPIC, driver: "anthropic")
    context = AIBackend::RubyLLM.new(@user, @assistant).send(:ruby_llm_context)
    assert_nil context.anthropic_api_base

    @assistant.language_model.api_service.update!(url: APIService::URL_GEMINI, driver: "gemini")
    context = AIBackend::RubyLLM.new(@user, @assistant).send(:ruby_llm_context)
    assert_nil context.gemini_api_base
  end

  test "build_chat sends OpenRouter attribution headers only for the OpenRouter identity" do
    @assistant.language_model.api_service.update!(url: APIService::URL_OPENROUTER, driver: "openai")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    chat = backend.send(:build_chat)
    assert_equal({ "HTTP-Referer" => Rails.application.config.x.app_url.to_s, "X-Title" => Setting.product_name.to_s }, chat.headers)

    @assistant.language_model.api_service.update!(url: APIService::URL_OPEN_AI)
    chat = backend.send(:build_chat)
    assert_empty chat.headers
  end

  # Phase 3 — Anthropic + Gemini/Groq text chat

  test "provider_for_url returns anthropic for Anthropic URL" do
    assert_equal :anthropic, AIBackend::RubyLLM.provider_for_url(APIService::URL_ANTHROPIC)
  end

  test "provider_for_url returns gemini for Gemini URL" do
    assert_equal :gemini, AIBackend::RubyLLM.provider_for_url(APIService::URL_GEMINI)
  end

  test "provider_for_url returns openai for OpenAI URL" do
    assert_equal :openai, AIBackend::RubyLLM.provider_for_url(APIService::URL_OPEN_AI)
  end

  test "provider_for_url returns openai for Groq URL" do
    assert_equal :openai, AIBackend::RubyLLM.provider_for_url(APIService::URL_GROQ)
  end

  test "test_execute uses anthropic provider for Anthropic URL" do
    TestClient::RubyLLM::Chat.stub :text, "Bonjour" do
      result = AIBackend::RubyLLM.test_execute(APIService::URL_ANTHROPIC, "abc", "claude-3-opus")
      assert_equal "Bonjour", result
    end
  end

  test "test_execute uses gemini provider for Gemini URL" do
    TestClient::RubyLLM::Chat.stub :text, "Hallo" do
      result = AIBackend::RubyLLM.test_execute(APIService::URL_GEMINI, "abc", "gemini-pro")
      assert_equal "Hallo", result
    end
  end

  test "test_execute builds the chat with a context carrying the token and base URL" do
    captured = nil
    original_new = TestClient::RubyLLM::Chat.method(:new)
    capture = ->(**kwargs) { captured = kwargs; original_new.call(**kwargs) }

    TestClient::RubyLLM::Chat.stub :new, capture do
      TestClient::RubyLLM::Chat.stub :text, "Hi" do
        AIBackend::RubyLLM.test_execute(APIService::URL_GROQ, "groq-key", "llama-3")
      end
    end

    assert_equal "llama-3", captured[:model], "The chat should be built for the model under test"
    assert_equal :openai, captured[:provider], "Groq should ride the openai-compatible provider"
    assert_equal "groq-key", captured[:context].openai_api_key, "The context should carry the service token"
    assert_equal APIService::URL_GROQ, captured[:context].openai_api_base, "The context should point at the service URL"
  end

  test "test_execute probes a proxy URL in the service row's dialect" do
    captured = nil
    original_new = TestClient::RubyLLM::Chat.method(:new)
    capture = ->(**kwargs) { captured = kwargs; original_new.call(**kwargs) }

    TestClient::RubyLLM::Chat.stub :new, capture do
      TestClient::RubyLLM::Chat.stub :text, "Hi" do
        AIBackend::RubyLLM.test_execute("https://anthropic-gateway.example.com/", "tok", "claude-mini", driver: "anthropic")
      end
    end

    assert_equal :anthropic, captured[:provider], "The row's driver, not the URL, picks the dialect"
    assert_equal "tok", captured[:context].anthropic_api_key
    assert_equal "https://anthropic-gateway.example.com/", captured[:context].anthropic_api_base
  end

  test "test_execute keeps the URL guess for rows that don't carry a driver" do
    captured = nil
    original_new = TestClient::RubyLLM::Chat.method(:new)
    capture = ->(**kwargs) { captured = kwargs; original_new.call(**kwargs) }

    TestClient::RubyLLM::Chat.stub :new, capture do
      TestClient::RubyLLM::Chat.stub :text, "Hi" do
        AIBackend::RubyLLM.test_execute("https://anthropic-gateway.example.com/", "tok", "claude-mini")
      end
    end

    assert_equal :openai, captured[:provider], "Without a driver the URL-substring guess stands in"
  end

  test "test_execute returns an error string when RubyLLM rejects the key" do
    TestClient::RubyLLM::Chat.stub :error_to_raise, ::RubyLLM::UnauthorizedError.new("401 bad key") do
      assert_equal "Error: 401 bad key", AIBackend::RubyLLM.test_execute(APIService::URL_OPEN_AI, "bad", "gpt-4o"),
        "A rejected key should come back as an error string, not raise"
    end
  end

  test "test_execute returns an error string when RubyLLM rejects the model" do
    TestClient::RubyLLM::Chat.stub :error_to_raise, ::RubyLLM::BadRequestError.new("400 model not found") do
      assert_equal "Error: 400 model not found", AIBackend::RubyLLM.test_execute(APIService::URL_ANTHROPIC, "abc", "claude-retired"),
        "A rejected model should come back as an error string, not raise"
    end
  end

  test "ruby_llm_context sets anthropic_api_key for anthropic driver" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal @assistant.language_model.api_service.effective_token, context.anthropic_api_key
  end

  test "ruby_llm_context sets gemini_api_key for gemini driver" do
    @assistant.language_model.api_service.update!(driver: "gemini")
    backend = AIBackend::RubyLLM.new(@user, @assistant)

    context = backend.send(:ruby_llm_context)
    assert_equal @assistant.language_model.api_service.effective_token, context.gemini_api_key
  end

  test "build_chat uses provider_slug for anthropic" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    chat_class = AIBackend::RubyLLM.gem_class

    chat_class.stub :new, ->(**kwargs) { kwargs } do
      chat_args = backend.send(:build_chat)
      assert_equal :anthropic, chat_args[:provider]
    end
  end

  test "build_chat uses provider_slug for gemini" do
    @assistant.language_model.api_service.update!(driver: "gemini")
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    chat_class = AIBackend::RubyLLM.gem_class

    chat_class.stub :new, ->(**kwargs) { kwargs } do
      chat_args = backend.send(:build_chat)
      assert_equal :gemini, chat_args[:provider]
    end
  end

  test "stream_next_conversation_message works with anthropic driver" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "Claude streaming" do
      chunks = []
      result = backend.stream_next_conversation_message { chunks << it }
      assert_equal ["Claude streaming"], chunks
      assert_nil result
    end
  end

  test "stream_next_conversation_message works with gemini driver" do
    @assistant.language_model.api_service.update!(driver: "gemini")
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "Gemini streaming" do
      chunks = []
      result = backend.stream_next_conversation_message { chunks << it }
      assert_equal ["Gemini streaming"], chunks
      assert_nil result
    end
  end

  # Phase 4 — Image/PDF attachment parity

  test "preceding_conversation_messages includes image attachments when supports_images is true" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_images: true, supports_tools: false)
    conversation = conversations(:attachments)
    message = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: assistant,
      index: conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, message)
    msgs = backend.send(:preceding_conversation_messages)

    message_with_attachments = msgs.find { it[:attachments].present? }
    assert message_with_attachments, "Should find a message with attachments for image attachments"
    assert message_with_attachments[:attachments].any?, "The message should have attachments"
  end

  test "preceding_conversation_messages attaches an image SHRUNK to its large variant" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_images: true, supports_tools: false)
    conversation = Conversation.create!(user: @user, assistant: assistant, title: "Photo Test")
    message = conversation.messages.create!(role: "user", content_text: "What car is this?", assistant: assistant)
    message.documents.create!(file: Rack::Test::UploadedFile.new(file_fixture("racecar.jpg"), "image/jpeg"))
    reply = conversation.messages.create!(role: "assistant", content_text: "Let me look", assistant: assistant)

    attachment = AIBackend::RubyLLM.new(@user, assistant, conversation, reply).send(:preceding_conversation_messages).first[:attachments].sole
    image = MiniMagick::Image.read(attachment.content)

    assert_equal [1200, 800], image.dimensions, "The 4104x2736 upload should be sent resized to fit 1200x900"
    assert_equal "image/jpeg", attachment.mime_type, "The resized image should keep its type"
  end

  test "preceding_conversation_messages does not include attachments when supports_images is false" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_images: false, supports_tools: false)
    conversation = conversations(:attachments)
    message = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: assistant,
      index: conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, message)
    msgs = backend.send(:preceding_conversation_messages)

    msgs_with_attachments = msgs.filter_map { it if it[:attachments].present? }
    assert_empty msgs_with_attachments, "Should not have any attachments when supports_images is false"
  end

  test "preceding_conversation_messages attaches the assistant's context images to the first user message only" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_images: true, supports_tools: false)
    assistant.documents.create!(file: Rack::Test::UploadedFile.new(file_fixture("cat.png"), "image/png"))
    conversation = conversations(:hello_claude)

    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, conversation.latest_message_for_version(:latest))
    first_user, _reply, newest_user = backend.send(:preceding_conversation_messages)

    assert first_user[:attachments].present?, "The first user message should carry attachments"
    assert_equal [:image], first_user[:attachments].map(&:type), "The context image should be attached"
    assert_instance_of String, newest_user[:content], "Later messages should stay text-only"
  end

  test "preceding_conversation_messages attaches a PDF natively when the model supports PDFs" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_pdf: true, supports_tools: false)

    content = backend_replying_to_pdf(assistant, "quarterly.pdf", file_fixture("quarterly.pdf").binread).send(:preceding_conversation_messages).first

    assert_equal [:pdf], content[:attachments].map(&:type)
    refute_includes content[:content], "PDF Document"
  end

  test "preceding_conversation_messages inlines a PDF's text for a model without PDF or image support" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_pdf: false, supports_images: false, supports_tools: false)

    content = backend_replying_to_pdf(assistant, "quarterly.pdf", file_fixture("quarterly.pdf").binread).send(:preceding_conversation_messages).first

    assert_instance_of String, content[:content]
    refute content[:attachments].present?
    assert_includes content[:content], "[PDF Document: quarterly.pdf]\nQuarterly numbers"
  end

  test "preceding_conversation_messages says so when a PDF's text cannot be extracted" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_pdf: false, supports_tools: false)

    content = backend_replying_to_pdf(assistant, "corrupted.pdf", "%PDF-1.4\ncorrupted content").send(:preceding_conversation_messages).first[:content]

    assert_includes content, "[PDF Document: corrupted.pdf - Unable to extract text from this PDF]"
  end

  test "preceding_conversation_messages appends the current time to the newest user message only" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_tools: false)
    conversation = Conversation.create!(user: @user, assistant: assistant, title: "Time")
    conversation.messages.create!(role: "user", content_text: "First", assistant: assistant) # each user message gets a blank reply
    conversation.messages.create!(role: "user", content_text: "Second", assistant: assistant)
    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, conversation.messages.ordered.last)

    msgs = backend.stub(:current_time_note, "NOTE") { backend.send(:preceding_conversation_messages) }

    assert_equal ["First", "", "Second\n\nNOTE"], msgs.pluck(:content)
  end

  test "stream_next_conversation_message marks the system prompt cacheable for Anthropic" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_tools: false)
    backend = AIBackend::RubyLLM.new(@user, assistant, conversations(:hello_claude), conversations(:hello_claude).latest_message_for_version(:latest))

    TestClient::RubyLLM::Chat.stub(:text, "Hi") { backend.stream_next_conversation_message { |chunk| } }

    instructions = TestClient::RubyLLM::Chat.instructions
    assert_instance_of String, instructions
    assert_equal true, TestClient::RubyLLM::Chat.cache_until_here
  end

  test "stream_next_conversation_message leaves the system prompt as unmarked text for OpenAI" do
    @assistant.language_model.update!(supports_tools: false)
    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, @conversation.latest_message_for_version(:latest))

    TestClient::RubyLLM::Chat.stub(:text, "Hi") { backend.stream_next_conversation_message { |chunk| } }

    assert_instance_of String, TestClient::RubyLLM::Chat.instructions
    assert_equal false, TestClient::RubyLLM::Chat.cache_until_here
  end

  test "sanitize_content removes json_of_generated_image from JSON content" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: '{"prompt_given":"cat","json_of_generated_image":"base64data","message_to_user":"image"}',
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    result = backend.send(:sanitize_content, message)

    parsed = JSON.parse(result)
    refute parsed.has_key?("json_of_generated_image"), "Should remove json_of_generated_image"
    assert_equal "cat", parsed["prompt_given"]
  end

  test "sanitize_content passes through plain text unchanged" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: "Hello, how are you?",
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    result = backend.send(:sanitize_content, message)

    assert_equal "Hello, how are you?", result
  end

  test "sanitize_content returns empty string for nil content" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    result = backend.send(:sanitize_content, message)

    assert_equal "", result
  end

  test "stream_next_conversation_message works with image attachments" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_images: true, supports_tools: false)
    conversation = conversations(:attachments)
    message = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: assistant,
      index: conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "I see a cat" do
      chunks = []
      result = backend.stream_next_conversation_message { chunks << it }
      assert_equal ["I see a cat"], chunks
      assert_nil result
    end
  end

  test "image attachment streaming produces vision response with openai driver" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.api_service.update!(driver: "openai")
    assistant.language_model.update!(supports_images: true, supports_tools: false)
    conversation = conversations(:attachments)
    message = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: assistant,
      index: conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "OpenAI sees a feline" do
      chunks = []
      result = backend.stream_next_conversation_message { chunks << it }
      assert_equal ["OpenAI sees a feline"], chunks
      assert_nil result
    end
  end

  test "image attachment streaming produces vision response with anthropic driver" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.api_service.update!(driver: "anthropic")
    assistant.language_model.update!(supports_images: true, supports_tools: false)
    conversation = conversations(:attachments)
    message = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: assistant,
      index: conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "Claude sees a feline" do
      chunks = []
      result = backend.stream_next_conversation_message { chunks << it }
      assert_equal ["Claude sees a feline"], chunks
      assert_nil result
    end
  end

  test "image attachment streaming produces vision response with gemini driver" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.api_service.update!(driver: "gemini")
    assistant.language_model.update!(supports_images: true, supports_tools: false)
    conversation = conversations(:attachments)
    message = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: assistant,
      index: conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "Gemini sees a feline" do
      chunks = []
      result = backend.stream_next_conversation_message { chunks << it }
      assert_equal ["Gemini sees a feline"], chunks
      assert_nil result
    end
  end

  test "preceding_conversation_messages preserves text alongside image attachments" do
    assistant = assistants(:keith_claude35)
    assistant.language_model.update!(supports_images: true, supports_tools: false)
    conversation = conversations(:attachments)
    message = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: assistant,
      index: conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, assistant, conversation, message)
    msgs = backend.send(:preceding_conversation_messages)

    mixed_msg = msgs.find { it[:attachments].present? }
    assert mixed_msg, "Should find a message with mixed content"
    assert mixed_msg[:content].present?, "Content text should be preserved alongside attachments"
    assert mixed_msg[:attachments].any?, "Attachments should be present"
  end

  # Phase 5 — Tool/function calling parity

  test "ConfigurationError inherits from AIBackend::ConfigurationError" do
    assert AIBackend::RubyLLM::ConfigurationError < AIBackend::ConfigurationError
  end

  test "get_oneoff_message with json: true appends a JSON-coercion instruction" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    TestClient::RubyLLM::Chat.stub :text, '{"topic":"Hi"}' do
      backend.get_oneoff_message("Extract a topic", ["Hello"], json: true)
    end
    assert_includes TestClient::RubyLLM::Chat.instructions, "Respond with ONLY valid JSON"
  end

  test "get_oneoff_message without json does not append the JSON instruction" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    TestClient::RubyLLM::Chat.stub :text, "Plain" do
      backend.get_oneoff_message("Extract a topic", ["Hello"])
    end
    refute_includes TestClient::RubyLLM::Chat.instructions, "Respond with ONLY valid JSON"
  end

  test "tool_instances maps each Toolbox tool to a RubyLLM tool" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    instances = backend.send(:tool_instances)

    assert instances.all? { it.is_a?(Toolbox::RubyLLMTool) }, "Every tool should be a Toolbox::RubyLLMTool"
    assert_includes instances.map(&:name), "helloworld_hi"
    assert_includes instances.map(&:name), "openmeteo_get_current_and_todays_weather"
  end

  test "tools are not enabled for Groq URL" do
    @assistant.language_model.api_service.update!(url: APIService::URL_GROQ, driver: "openai")
    @assistant.language_model.update!(supports_tools: true)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    assert_not backend.send(:tools_enabled?)
  end

  test "tools are enabled for a canonical OpenAI service when supports_tools is true" do
    @assistant.language_model.update!(supports_tools: true)
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    assert backend.send(:tools_enabled?)
  end

  test "stream_next_conversation_message registers the toolbox tools on the chat only when they're enabled" do
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    @assistant.language_model.update!(supports_tools: true)
    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.instance_variable_set(:@tools, nil)
    TestClient::RubyLLM::Chat.stub :text, "Hello" do
      backend.stream_next_conversation_message { |c| }
    end
    assert_includes TestClient::RubyLLM::Chat.tools.map(&:name), "helloworld_hi",
      "The chat should carry the toolbox schemas so the provider can request tools"

    @assistant.language_model.update!(supports_tools: false)
    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.instance_variable_set(:@tools, nil)
    TestClient::RubyLLM::Chat.stub :text, "Hello" do
      backend.stream_next_conversation_message { |c| }
    end
    assert_nil TestClient::RubyLLM::Chat.tools, "No with_tools call should reach the chat when tools are disabled"
  end

  test "stream_next_conversation_message returns a formatted tool call when the model requests one" do
    @assistant.language_model.update!(supports_tools: true)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :function, "helloworld_hi" do
      result = backend.stream_next_conversation_message { |c| }
      assert_equal 1, result.length
      assert_equal "function", result[0][:type]
      assert_equal "helloworld_hi", result[0][:function][:name]
      assert_equal TestClient::RubyLLM::Chat.id, result[0][:id]
      assert_includes result[0][:function][:arguments], "Austin"
    end
  end

  test "stream_next_conversation_message returns parallel tool calls with distinct ids" do
    @assistant.language_model.update!(supports_tools: true)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :function, "helloworld_hi" do
      TestClient::RubyLLM::Chat.stub :num_tool_calls, 2 do
        result = backend.stream_next_conversation_message { |c| }
        assert_equal 2, result.length
        assert_equal [0, 1], result.map { it[:index] }
        assert_operator result.map { it[:id] }.uniq.length, :>, 1
      end
    end
  end

  # Gemini 3 rejects a functionCall replayed without the thought signature it
  # issued, so the signature has to survive the round trip through the database.

  test "stream_next_conversation_message keeps the thought signature on a tool call" do
    @assistant.language_model.update!(supports_tools: true)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :function, "helloworld_hi" do
      TestClient::RubyLLM::Chat.stub :thought_signature, "sig-abc" do
        result = backend.stream_next_conversation_message { |c| }
        assert_equal "sig-abc", result[0][:thought_signature]
      end
    end
  end

  test "stream_next_conversation_message omits the thought signature when the provider issues none" do
    @assistant.language_model.update!(supports_tools: true)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :function, "helloworld_hi" do
      result = backend.stream_next_conversation_message { |c| }
      refute_includes result[0].keys, :thought_signature
    end
  end

  test "preceding_conversation_messages replays the stored thought signature" do
    @assistant.language_model.update!(supports_tools: true)
    conversation = @conversation

    conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      content_tool_calls: [
        { type: "function", id: "call_123", thought_signature: "sig-abc",
          function: { name: "helloworld_hi", arguments: '{"name":"Keith"}' } },
      ]
    )
    follow_up = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, conversation, follow_up)
    msgs = backend.send(:preceding_conversation_messages)

    assistant_replay = msgs.find { it[:role] == :assistant && it[:tool_calls].present? }
    assert_equal "sig-abc", assistant_replay[:tool_calls]["call_123"].thought_signature
  end

  test "stream_next_conversation_message does NOT offer AskUser when replying to speech" do
    @assistant.language_model.update!(supports_tools: true)
    @conversation.messages.create!(role: :user, content_text: "Help me pick", assistant: @assistant, spoken: true)
    reply = @conversation.latest_message_for_version(:latest)

    stream_text_reply(reply)

    tool_names = TestClient::RubyLLM::Chat.tools.map(&:name)
    refute_includes tool_names, "askuser_ask_user", "A spoken conversation can't show buttons, so the model shouldn't ask with them"
    assert_includes tool_names, "helloworld_hi", "The other tools should still be offered"
  end

  test "stream_next_conversation_message OFFERS AskUser for a typed message" do
    @assistant.language_model.update!(supports_tools: true)

    stream_text_reply

    assert_includes TestClient::RubyLLM::Chat.tools.map(&:name), "askuser_ask_user", "A typed conversation can show the choices"
  end

  test "preceding_conversation_messages replays an answered AskUser as tool result THEN user message" do
    @assistant.language_model.update!(supports_tools: true)
    ask_call = { type: "function", id: "call_ask", function: { name: "askuser_ask_user", arguments: '{"question":"Which?","choices":["A","B"]}' } }
    @conversation.messages.create!(role: :assistant, content_text: nil, assistant: @assistant, content_tool_calls: [ask_call])
    @conversation.messages.create!(role: :tool, assistant: @assistant, tool_call_id: "call_ask", content_tool_calls: ask_call,
      content_text: { message_to_user: "Which?", choices: ["A", "B"] }.to_json)
    @conversation.messages.create!(role: :user, content_text: "A", assistant: @assistant)
    reply = @conversation.latest_message_for_version(:latest)

    msgs = AIBackend::RubyLLM.new(@user, @assistant, @conversation, reply).send(:preceding_conversation_messages)

    assert_equal [:assistant, :tool, :user], msgs.last(3).map { it[:role].to_sym }, "The answer should follow the question's tool result"
    assert_equal "call_ask", msgs.last(2).first[:tool_call_id], "The tool result should answer the AskUser call"
    assert_equal "A", msgs.last[:content].split("\n\n").first, "The picked choice should be the user's message"
  end

  test "preceding_conversation_messages replays tool calls and tool results" do
    @assistant.language_model.update!(supports_tools: true)
    conversation = @conversation

    conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      content_tool_calls: [
        { type: "function", id: "call_123", function: { name: "helloworld_hi", arguments: '{"name":"Keith"}' } },
      ]
    )
    conversation.messages.create!(
      role: :tool,
      content_text: "Hello, Keith!".to_json,
      assistant: @assistant,
      tool_call_id: "call_123",
      content_tool_calls: [
        { type: "function", id: "call_123", function: { name: "helloworld_hi", arguments: '{"name":"Keith"}' } },
      ]
    )
    follow_up = conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, conversation, follow_up)
    msgs = backend.send(:preceding_conversation_messages)

    tool_replay = msgs.find { it[:role] == :tool }
    assert tool_replay, "expected a tool result message to be replayed"
    assert_equal "call_123", tool_replay[:tool_call_id]
    assert_equal "Hello, Keith!".to_json, tool_replay[:content]

    assistant_replay = msgs.find { it[:role] == :assistant && it[:tool_calls].present? }
    assert assistant_replay, "expected the assistant tool-call message to be replayed"
    assert_equal "helloworld_hi", assistant_replay[:tool_calls]["call_123"].name
    assert_equal({ "name" => "Keith" }, assistant_replay[:tool_calls]["call_123"].arguments)
  end

  # Error contract: errors raised at the chat.complete boundary (where the gem
  # raises them) must map to the unified contract, not only chunk-level errors.

  test "stream_next_conversation_message maps a complete-level UnauthorizedError to ConfigurationError" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :error_to_raise, ::RubyLLM::UnauthorizedError.new("401 bad key") do
      assert_raises(AIBackend::RubyLLM::ConfigurationError) do
        backend.stream_next_conversation_message { |c| }
      end
    end
  end

  test "stream_next_conversation_message maps a complete-level RateLimitError to Faraday::TooManyRequestsError" do
    @assistant.language_model.update!(supports_tools: false)
    message = @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :error_to_raise, ::RubyLLM::RateLimitError.new("429 rate limited") do
      assert_raises(Faraday::TooManyRequestsError) do
        backend.stream_next_conversation_message { |c| }
      end
    end
  end

  test "get_oneoff_message maps a complete-level UnauthorizedError to ConfigurationError" do
    backend = AIBackend::RubyLLM.new(@user, @assistant)
    TestClient::RubyLLM::Chat.stub :error_to_raise, ::RubyLLM::UnauthorizedError.new("401 bad key") do
      assert_raises(AIBackend::RubyLLM::ConfigurationError) do
        backend.get_oneoff_message("Extract a topic", ["Hello"])
      end
    end
  end


  # Provider web search

  test "stream_next_conversation_message sends web_search and web_fetch to an ANTHROPIC model when the user turned provider web search on" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: true)
    @user.update!(provider_web_search: true)

    stream_text_reply

    assert_equal [:web_search, :web_fetch], TestClient::RubyLLM::Chat.provider_tools, "Anthropic should get its server-side web tools"
  end

  test "stream_next_conversation_message LEAVES OUT brave search when Anthropic's web search is on" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: true)
    @user.update!(provider_web_search: true)

    Current.set(user: @user) { stream_text_reply }

    tool_names = TestClient::RubyLLM::Chat.tools.map(&:name)
    refute tool_names.any? { it.start_with?("bravesearch_") }, "The model should see only one search tool"
    assert_includes tool_names, "helloworld_hi", "The other HostedGPT tools should still be offered"
  end

  test "stream_next_conversation_message KEEPS brave search when provider web search is off" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: true)

    Current.set(user: @user) { stream_text_reply }

    assert_includes TestClient::RubyLLM::Chat.tools.map(&:name), "bravesearch_brave_search", "Brave search is the web search without the setting"
  end

  test "stream_next_conversation_message sends no provider tools when the user LEFT provider web search OFF" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: true)

    stream_text_reply

    assert_empty TestClient::RubyLLM::Chat.provider_tools, "Provider tools are opt-in"
  end

  test "stream_next_conversation_message sends no provider tools to an OPENAI model even with the setting on" do
    @assistant.language_model.update!(supports_tools: true)
    @user.update!(provider_web_search: true)

    stream_text_reply

    assert_empty TestClient::RubyLLM::Chat.provider_tools, "Only Anthropic gets provider tools for now"
  end

  test "stream_next_conversation_message sends no provider tools to an Anthropic model WITHOUT tool support" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: false)
    @user.update!(provider_web_search: true)

    stream_text_reply

    assert_empty TestClient::RubyLLM::Chat.provider_tools, "A model that can't take tools can't take provider tools"
  end

  test "stream_next_conversation_message still returns a HostedGPT tool call when provider tools are on" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: true)
    @user.update!(provider_web_search: true)
    message = thinking_message

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :function, "helloworld_hi" do
      result = backend.stream_next_conversation_message { |_| }
      assert_equal "helloworld_hi", result[0][:function][:name], "The Toolbox call should come back for the job to run"
    end
    assert_nil message.content_citations, "A tool-call message carries no citations"
  end

  test "stream_next_conversation_message saves the reply's citations on the message" do
    message = thinking_message
    citations = [
      ::RubyLLM::Citation.new(url: "https://rubyonrails.org/", title: "Ruby on Rails", cited_text: "Rails 9 is out"),
      ::RubyLLM::Citation.new(url: "https://guides.rubyonrails.org/", title: nil, cited_text: nil),
    ]

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :citations, citations do
      TestClient::RubyLLM::Chat.stub :text, "Rails 9 is out" do
        backend.stream_next_conversation_message { |_| }
      end
    end

    assert_equal(
      [
        { "url" => "https://rubyonrails.org/", "title" => "Ruby on Rails", "cited_text" => "Rails 9 is out" },
        { "url" => "https://guides.rubyonrails.org/", "title" => nil, "cited_text" => nil },
      ],
      message.content_citations,
      "Each citation should be saved with its url, title and cited text"
    )
  end

  test "stream_next_conversation_message leaves content_citations nil for a reply WITHOUT citations" do
    message = thinking_message

    stream_text_reply(message)

    assert_nil message.content_citations, "No citations means nothing to store"
  end

  private

  def stream_text_reply(message = thinking_message)
    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    TestClient::RubyLLM::Chat.stub :text, "Hello" do
      backend.stream_next_conversation_message { |_| }
    end
  end

  def backend_replying_to_pdf(assistant, filename, pdf_bytes)
    conversation = Conversation.create!(user: @user, assistant: assistant, title: "PDF Test")
    message = conversation.messages.create!(role: "user", content_text: "Check this document", assistant: assistant)
    message.documents.create!(file: { io: StringIO.new(pdf_bytes), filename:, content_type: "application/pdf" })
    reply = conversation.messages.create!(role: "assistant", content_text: "Let me check", assistant: assistant)

    AIBackend::RubyLLM.new(@user, assistant, conversation, reply)
  end

  # Extended thinking

  def thinking_message
    @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      index: @conversation.messages.maximum(:index).to_i + 1,
      version: :latest
    )
  end

  test "stream_next_conversation_message turns on adaptive thinking for an Anthropic model that supports it" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: false, supports_thinking: true)

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, thinking_message)
    TestClient::RubyLLM::Chat.stub :text, "Claude streaming" do
      backend.stream_next_conversation_message { |_| }
    end

    assert_equal({ effort: "high", display: "summarized" }, TestClient::RubyLLM::Chat.thinking_config)
    assert_equal({ max_tokens: 16_000 }, TestClient::RubyLLM::Chat.provider_options)
  end

  test "stream_next_conversation_message leaves thinking off for a model that doesn't support it" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: false, supports_thinking: false)

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, thinking_message)
    TestClient::RubyLLM::Chat.stub :text, "Claude streaming" do
      backend.stream_next_conversation_message { |_| }
    end

    assert_nil TestClient::RubyLLM::Chat.thinking_config
  end

  test "stream_next_conversation_message requests summarized thinking for supported OpenAI models" do
    @assistant.language_model.update!(supports_tools: false, supports_thinking: true)

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, thinking_message)
    TestClient::RubyLLM::Chat.stub :text, "GPT streaming" do
      backend.stream_next_conversation_message { |_| }
    end

    assert_equal({ effort: "high", display: "summarized" }, TestClient::RubyLLM::Chat.thinking_config)
    assert_nil TestClient::RubyLLM::Chat.provider_options
  end

  test "stream_next_conversation_message requests summarized thinking for supported Gemini models" do
    @assistant.language_model.api_service.update!(driver: "gemini")
    @assistant.language_model.update!(api_name: "gemini-2.5-pro", supports_tools: false, supports_thinking: true)

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, thinking_message)
    TestClient::RubyLLM::Chat.stub :text, "GPT streaming" do
      backend.stream_next_conversation_message { |_| }
    end

    assert_equal({ budget: 16_000, display: "summarized" }, TestClient::RubyLLM::Chat.thinking_config)
    assert_nil TestClient::RubyLLM::Chat.provider_options
  end

  test "stream_next_conversation_message keeps thinking out of the content and stores it with its signature" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: false, supports_thinking: true)
    message = thinking_message

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    thinking = ::RubyLLM::Thinking.build(text: "Let me work through this...", signature: "sig-abc")
    chunks = []
    TestClient::RubyLLM::Chat.stub :thinking, thinking do
      TestClient::RubyLLM::Chat.stub :text, "The answer is 42." do
        backend.stream_next_conversation_message { chunks << it }
      end
    end

    assert_equal ["", "The answer is 42."], chunks
    assert_equal "Let me work through this...", message.thinking_text
    assert_equal "sig-abc", message.thinking_signature
  end

  test "stream_handler appends thinking deltas and keeps the first signature" do
    message = thinking_message
    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    backend.instance_variable_set(:@stream_response_text, "")
    handler = backend.send(:stream_handler)

    chunks = []
    handler.call(OpenStruct.new(content: nil, thinking: ::RubyLLM::Thinking.build(text: "Let me ")), ->(c) { chunks << c })
    handler.call(OpenStruct.new(content: nil, thinking: ::RubyLLM::Thinking.build(text: "think.")), ->(c) { chunks << c })
    handler.call(OpenStruct.new(content: nil, thinking: ::RubyLLM::Thinking.build(signature: "sig-abc")), ->(c) { chunks << c })
    handler.call(OpenStruct.new(content: "Done.", thinking: nil), ->(c) { chunks << c })

    assert_equal "Let me think.", message.thinking_text
    assert_equal "sig-abc", message.thinking_signature
    assert_equal ["", "", "", "Done."], chunks
  end

  test "stream_next_conversation_message keeps the thinking that preceded a tool call" do
    @assistant.language_model.api_service.update!(driver: "anthropic")
    @assistant.language_model.update!(supports_tools: true, supports_thinking: true)
    message = thinking_message

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, message)
    thinking = ::RubyLLM::Thinking.build(text: "I should look up the weather.", signature: "sig-tool")
    result = nil
    TestClient::RubyLLM::Chat.stub :thinking, thinking do
      TestClient::RubyLLM::Chat.stub :function, "helloworld_hi" do
        result = backend.stream_next_conversation_message { |_| }
      end
    end

    assert_equal "helloworld_hi", result.first.dig(:function, :name)
    assert_equal "I should look up the weather.", message.thinking_text
    assert_equal "sig-tool", message.thinking_signature
  end

  test "preceding_conversation_messages replays signed thinking on a tool call and on a text reply" do
    @assistant.language_model.update!(supports_tools: true)
    @conversation.messages.create!(
      role: :assistant,
      content_text: nil,
      assistant: @assistant,
      thinking_text: "I should look it up.",
      thinking_signature: "sig-tool",
      content_tool_calls: [
        { type: "function", id: "call_123", function: { name: "helloworld_hi", arguments: '{"name":"Keith"}' } },
      ]
    )
    @conversation.messages.create!(
      role: :assistant,
      content_text: "Hi Keith",
      assistant: @assistant,
      thinking_text: "Now I can answer.",
      thinking_signature: "sig-text"
    )
    follow_up = @conversation.messages.create!(role: :assistant, content_text: nil, assistant: @assistant, version: :latest)

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, follow_up)
    msgs = backend.send(:preceding_conversation_messages)

    tool_call_replay = msgs.find { it[:role] == :assistant && it[:tool_calls].present? }
    assert_equal "I should look it up.", tool_call_replay[:thinking].text
    assert_equal "sig-tool", tool_call_replay[:thinking].signature

    text_replay = msgs.find { it[:content] == "Hi Keith" }
    assert_equal "sig-text", text_replay[:thinking].signature
  end

  test "preceding_conversation_messages doesn't replay thinking that never got its signature" do
    @conversation.messages.create!(
      role: :assistant,
      content_text: "Partial",
      assistant: @assistant,
      thinking_text: "Cut off before the signature",
      thinking_signature: nil
    )
    follow_up = @conversation.messages.create!(role: :assistant, content_text: nil, assistant: @assistant, version: :latest)

    backend = AIBackend::RubyLLM.new(@user, @assistant, @conversation, follow_up)
    msgs = backend.send(:preceding_conversation_messages)

    replay = msgs.find { it[:content] == "Partial" }
    refute replay.key?(:thinking)
    msgs.each { refute it.key?(:thinking) }
  end
end

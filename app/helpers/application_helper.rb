module ApplicationHelper
  # Tailwind only emits classes it finds written out in full in the source, so
  # a size must resolve to a literal "w-N h-N" rather than be interpolated as
  # "w-#{size}" (which the scanner can't see and silently drops from the build).
  SQUARE_SIZE_CLASSES = {
    6  => "w-6 h-6",
    7  => "w-7 h-7",
    16 => "w-16 h-16",
  }.freeze

  def square_size_classes(size) = SQUARE_SIZE_CLASSES.fetch(size)

  # The sidebar renders a row per conversation; resolve the reaction flag once per request
  # instead of querying the admin override for every row.
  def chat_reactions_enabled?
    @chat_reactions_enabled = Feature.chat_reactions? unless defined?(@chat_reactions_enabled)
    @chat_reactions_enabled
  end

  def at_most_two_initials(initials)
    return initials if initials.nil? || initials.length <= 2
    initials[0] + initials[-1]
  end

  def spinner(opts = {})
    html = <<~HTML
      <svg class="animate-spin -ml-1 mr-3 #{square_size_classes(opts[:size])} #{opts[:class]}" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24">
        <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
        <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
      </svg>
    HTML
    html.html_safe
  end

  def icon(name, opts = {})
    opts = opts.deep_symbolize_keys

    variant = opts[:variant]&.to_sym || :solid
    default_size = case variant
      when :outline, :solid
        24
      when :mini
        20
      when :micro
        16
      end

    size = opts[:size] || default_size
    classes = opts[:class] || ""
    classes += " icon block "
    raise "Do not include w-# or h-# in the class, use :size instead" if classes.match?(/(\bw-|\bh-)/)
    title = opts.delete(:title)

    if title
      direction = opts.delete(:tooltip) || "bottom"
      data = opts.delete(:data) || {}

      content_tag(:span,
        class: classes + " tooltip tooltip-#{direction} hover:tooltip-open",
        style: "width: #{size}px; height: #{size}px;",
        data: { tip: title.to_s }.merge(data),
        **opts.except(:class, :size, :variant, :svg)
      ) do
        heroicon name, **opts.slice(:size, :variant).merge(opts[:svg] || {})
      end
    else
      content_tag(:span,
        class: classes,
        style: "width: #{size}px; height: #{size}px;",
        **opts.except(:class, :size, :variant, :svg)
      ) do
        heroicon name, **opts.merge(opts[:svg] || {})
      end
    end
  end

  def action_icon(name, **opts)
    icon name, {
      variant: :outline,
      size: 22,
      class: "stroke-2 text-zinc-600 group-hover:text-zinc-900 dark:text-zinc-400 dark:group-hover:text-white"
    }.merge(opts)
  end

  def labeled_text_field(form, attribute, label, **options)
    div_tag class: "my-5" do
      form.label(attribute, label) +
        form.text_field(attribute, class: "block shadow rounded-md border border-gray-200 outline-none px-3 py-2 mt-2 w-full dark:text-black", **options)
    end
  end

  def labeled_select(form, attribute, label, choices, **options)
    div_tag class: "my-5" do
      form.label(attribute, label) +
        form.select(attribute, choices, {}, class: "block shadow rounded-md border border-gray-200 outline-none px-3 py-2 mt-2 w-full dark:text-black", **options)
    end
  end

  def labeled_time_zone_select(form, attribute, label, detect_browser: false)
    data = detect_browser ? { controller: "browser-time-zone", browser_time_zone_names_value: time_zone_names_by_iana.to_json } : {}
    div_tag class: "my-5" do
      form.label(attribute, label) +
        form.time_zone_select(attribute, ActiveSupport::TimeZone.us_zones, { default: Time.zone.name },
          class: "block shadow rounded-md border border-gray-200 outline-none px-3 py-2 mt-2 w-full dark:text-black", data:)
    end
  end

  # Browsers report IANA names; the select's options are Rails names. Several options share an
  # IANA name, so the one named after its city wins ("Asia/Tokyo" is Tokyo, not Osaka), then a
  # US one. Chrome reports UTC as plain "UTC", not "Etc/UTC".
  def time_zone_names_by_iana
    names = (ActiveSupport::TimeZone.us_zones + ActiveSupport::TimeZone.all).each_with_object({}) do |zone, names|
      iana = zone.tzinfo.name
      names[iana] = zone.name if names[iana].nil? || zone.name == iana.split("/").last.tr("_", " ")
    end
    names.merge("UTC" => "UTC")
  end

  def span_tag(content_or_options_with_block = nil, options = nil, &block)
    tag_with_content_or_block(:span, content_or_options_with_block, options, &block)
  end

  def div_tag(content_or_options_with_block = nil, options = nil, &block)
    tag_with_content_or_block(:div, content_or_options_with_block, options, &block)
  end

  def meta_tag(name, content) = tag.meta(name:, content:)

  def charset_tag(charset) = tag.meta(charset:)

  def viewport_tag(content) = tag.meta(name: "viewport", content:)

  def path_in_locale(locale)
    path, query = request.get? ? [request.path, request.query_parameters] : path_and_query_of_page_the_form_was_on
    "#{path}?#{query.merge("locale" => locale.to_s).to_query}"
  end

  def n_a_if_blank(value, n_a = I18n.t("app.helpers.application.not_available")) = value.blank? ? n_a : value.to_s

  def to_dollars(cents, precision: 2) = number_to_currency(cents / 100.0, precision:)

  # Profile picture helper methods
  def user_avatar_image_tag(user, variant: :small, **options)
    return nil unless user&.has_profile_picture? && user.profile_picture.variable?

    default_options = {
      alt: "#{user.name.full}'s profile picture",
      class: "w-full h-full object-cover"
    }

    image_tag(user.profile_picture_url(variant), **default_options.merge(options))
  end

  def user_avatar_url(user, variant: :small, fallback: nil)
    return fallback unless user&.has_profile_picture?
    user.profile_picture_url(variant) || fallback
  end

  private

  def path_and_query_of_page_the_form_was_on
    referer = URI.parse(request.referer.to_s)
    return [root_path, {}] if referer.path.blank?
    [referer.path, Rack::Utils.parse_nested_query(referer.query)]
  rescue URI::InvalidURIError
    [root_path, {}]
  end

  def tag_with_content_or_block(name, content_or_options_with_block, options, &block)
    if block_given?
      options = content_or_options_with_block if content_or_options_with_block.is_a?(Hash)
      content_tag(name, options, &block)
    else
      content_tag(name, content_or_options_with_block, options)
    end
  end
end

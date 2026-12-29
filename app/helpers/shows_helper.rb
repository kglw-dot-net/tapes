module ShowsHelper
  def show_rgb(show)
    rgb = show.color.to_s.match(/\A\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\z/)&.captures&.map(&:to_i)
    rgb if rgb&.all? { |c| c <= 255 }
  end

  # Generates CSS to be applied to body tag
  def show_palette_style(rgb)
    { l: ShowPalette.new(rgb, dark: false), d: ShowPalette.new(rgb, dark: true) }
      .flat_map { |suffix, palette| palette.to_h.map { |name, value| "--show-#{name}-#{suffix}: #{value}" } }
      .join("; ")
  end

  # Generates palettes for show pages
  class ShowPalette
    WHITE = [ 255, 255, 255 ].freeze
    BLACK = [ 0, 0, 0 ].freeze

    # daisyUI base colours
    THEMES = {
      light: { text: BLACK, page: [ 228, 228, 231 ], surface: WHITE, primary: [ 74, 0, 255 ], muted: [ 75, 85, 99 ], tint_toward: WHITE },
      dark: { text: WHITE, page: [ 24, 24, 27 ], surface: [ 29, 35, 42 ], primary: [ 116, 128, 255 ], muted: [ 166, 173, 187 ], tint_toward: BLACK }
    }.freeze

    PRIMARY = "var(--fallback-p,oklch(var(--p)))".freeze

    def initialize(rgb, dark:)
      @dark = dark
      @theme = THEMES[dark ? :dark : :light]
      @neutral = rgb.nil?
      @show = rgb
    end

    def to_h
      t = @theme

      # Shows without a colour keep the plain page background and use the usual primary colour
      if @neutral
        return {
          tint: rgb(t[:page]),
          ink: PRIMARY,
          'ink-text': PRIMARY,
          deep: PRIMARY,
          'deep-edge': "transparent",
          'on-deep': rgb(WHITE),
          btn: PRIMARY,
          'btn-edge': "transparent",
          'on-btn': rgb(WHITE)
        }
      end

      tint = first_mix(@show, t[:tint_toward], from: 0.4) { |c| readable_background?(c) } || t[:surface]
      ink = first_mix(@show, @dark ? WHITE : BLACK) { |c| contrast(c, t[:surface]) >= 3 && contrast(c, tint) >= 3 }
      ink_text = first_mix(@show, @dark ? WHITE : BLACK) { |c| contrast(c, t[:page]) >= 4.5 && contrast(c, tint) >= 4.5 }

      on_show = contrast(@show, BLACK) >= contrast(@show, WHITE) ? BLACK : WHITE
      vivid = contrast(@show, on_show) >= 7
      deep = vivid ? @show : first_mix(@show, BLACK) { |c| contrast(WHITE, c) >= 4.6 }
      btn = (vivid || @dark) ? deep : first_mix(@show, BLACK) { |c| contrast(WHITE, c) >= 4.6 && contrast(c, tint) >= 3 }
      on_deep = vivid ? on_show : WHITE

      {
        tint: rgb(tint),
        ink: rgb(ink),
        'ink-text': rgb(ink_text),
        deep: rgb(deep),
        'deep-edge': contrast(deep, t[:surface]) < 1.4 ? rgb(t[:text], 0.4) : "transparent",
        'on-deep': rgb(on_deep),
        btn: rgb(btn),
        'btn-edge': @dark && contrast(btn, tint) < 3 ? rgb(t[:text], 0.5) : "transparent",
        'on-btn': rgb(on_deep)
      }
    end

    private

    def readable_background?(c)
      return false if contrast(@theme[:muted], c) < 4.5 || contrast(@theme[:text], c) < 7

      @dark || contrast(@theme[:primary], c) >= 4.5
    end

    def first_mix(a, b, from: 0.0)
      steps = ((1.0 - from) / 0.02).round
      (0..steps).each do |i|
        c = mix(a, b, from + i * 0.02)
        return c if yield(c)
      end
      nil
    end

    def mix(a, b, t) = a.zip(b).map { |x, y| (x * (1 - t) + y * t).round }

    def luminance(c)
      r, g, b = c.map do |v|
        v /= 255.0
        v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055)**2.4
      end
      0.2126 * r + 0.7152 * g + 0.0722 * b
    end

    def contrast(a, b)
      x, y = [ luminance(a), luminance(b) ].sort.reverse
      (x + 0.05) / (y + 0.05)
    end

    def rgb(c, alpha = nil) = alpha ? "rgba(#{c.join(',')},#{alpha})" : "rgb(#{c.join(',')})"
  end
end
